import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_mobx/flutter_mobx.dart';

import '../../common/app_icons.dart';
import '../../common/app_text.dart';
import '../../common/app_theme.dart';
import '../../common/dimensions.dart';
import '../../models/community/shared_play.dart';
import '../../models/hive/player.dart';
import '../../models/play_stats_filter.dart';
import '../../services/community_client.dart';
import '../../stores/community_plays_store.dart';
import '../../stores/community_store.dart';
import '../../utilities/shared_plays_converter.dart';
import '../../widgets/common/page_container.dart';
import '../../widgets/common/section_tab_bar.dart';
import '../../widgets/player/player_profile_statistics_section.dart';
import '../../widgets/player/player_statistics_tabs.dart';
import '../../widgets/player_statistics/play_stats_filter_bar.dart';
import '../../widgets/player_statistics/player_statistics_row.dart';
import '../../widgets/player_statistics/search_selection_page.dart';
import '../community/crowns_tab.dart';
import '../period_review/period_review_tab.dart';
import '../player_statistics/player_statistics_view_model.dart';
import '../player_statistics/players_comparison_page.dart';
import '../player_statistics/players_ranking_page.dart';
import 'played_games_tab.dart';

/// All statistics in one place: the recap first, then a player, the games, the ranking and the
/// comparison of two players.
class StatisticsPage extends StatefulWidget {
  const StatisticsPage({
    required this.viewModel,
    required this.communityStore,
    required this.playsStore,
    super.key,
  });

  static const String pageRoute = '/statistics';

  final PlayerStatisticsViewModel viewModel;
  final CommunityStore communityStore;
  final CommunityPlaysStore playsStore;

  @override
  State<StatisticsPage> createState() => _StatisticsPageState();
}

class _StatisticsPageState extends State<StatisticsPage> {
  /// Shared by the tabs about a player.
  final _scope = ValueNotifier<PlayerStatisticsScope?>(null);
  late Player? _player = widget.viewModel.me;
  PlayStatsFilter _filter = const PlayStatsFilter();

  /// Whose plays are ranked, null for the ones on this phone.
  String? _communityId;
  String? _crownsCommunityId;
  CommunityPlays? _convertedPlays;
  PlayerStatisticsViewModel? _communityViewModel;

  @override
  void initState() {
    super.initState();
    if (widget.communityStore.isSignedIn) {
      unawaited(_loadCommunities());
    }
  }

  @override
  void dispose() {
    _scope.dispose();
    super.dispose();
  }

  /// The statistics of this phone are there without internet too.
  Future<void> _loadCommunities() async {
    try {
      await widget.playsStore.loadAll();
    } on CommunityException {
      return;
    }
  }

  @override
  Widget build(BuildContext context) => DefaultTabController(
        length: PlayerStatisticsPart.values.length + 5,
        child: Scaffold(
          appBar: AppBar(
            title: const Text(AppText.statisticsPageTitle, style: AppTheme.titleTextStyle),
            bottom: SectionTabBar(
              titles: [
                AppText.reviewPageTitle,
                for (final part in PlayerStatisticsPart.values) part.title,
                AppText.statisticsByGameTab,
                AppText.playersRankingPageTitle,
                AppText.championCrowns,
                AppText.playersComparisonPageTitle,
              ],
            ),
          ),
          body: SafeArea(
            child: PageContainer(
              child: TabBarView(
                children: [
                  KeptTab(child: PeriodReviewTab(viewModel: widget.viewModel)),
                  for (final part in PlayerStatisticsPart.values)
                    KeptTab(child: Observer(builder: (_) => _playerTab(part))),
                  KeptTab(child: PlayedGamesTab(viewModel: widget.viewModel)),
                  KeptTab(child: Observer(builder: (_) => _ranking())),
                  KeptTab(child: Observer(builder: (_) => _crowns())),
                  KeptTab(
                    child: PlayersComparisonPage(
                      viewModel: widget.viewModel,
                      initialPlayer: widget.viewModel.me,
                      isTab: true,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );

  Widget _playerTab(PlayerStatisticsPart part) {
    final player = _player;
    final me = widget.viewModel.me;
    return ListView(
      children: [
        PlayStatsFilterBar(
          filter: _filter,
          playedGames: const [],
          firstYear: widget.viewModel.firstYear,
          hasGameFilter: false,
          onChanged: (filter) => setState(() => _filter = filter),
          additionalFilters: [
            InkWell(
              onTap: () => _pickPlayer(),
              child: StatsFilterChip(
                label: player?.name ?? AppText.playersComparisonPickPlayer,
                isActive: true,
              ),
            ),
            if (me != null && player?.id != me.id)
              InkWell(
                onTap: () => setState(() => _player = me),
                child: const StatsFilterChip(
                  label: AppText.statisticsMe,
                  icon: AppIcons.thatIsMe,
                ),
              ),
          ],
        ),
        if (player == null)
          const Padding(
            padding: EdgeInsets.all(Dimensions.doubleStandardSpacing),
            child: Text(AppText.statisticsPickPlayer),
          )
        else
          PlayerStatisticsTabs(
            key: ValueKey(player.id),
            viewModel: widget.viewModel,
            player: player,
            playsStore: widget.playsStore,
            part: part,
            scope: _scope,
            filter: _filter,
          ),
      ],
    );
  }

  Widget _ranking() {
    final communities = [
      for (final community in widget.communityStore.communities)
        if (widget.playsStore.of(community.id)?.plays.isNotEmpty ?? false) community,
    ];
    final communityPlays = _communityId == null ? null : widget.playsStore.of(_communityId!);
    final ranking = PlayersRankingPage(
      key: ValueKey(communityPlays == null ? null : _communityId),
      viewModel: communityPlays == null ? widget.viewModel : _viewModelOf(communityPlays),
      isTab: true,
    );
    if (communities.isEmpty) {
      return ranking;
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.all(Dimensions.standardSpacing),
          child: Wrap(
            spacing: Dimensions.standardSpacing,
            runSpacing: Dimensions.standardSpacing,
            children: [
              _source(null, AppText.playerStatsOnThisPhone, AppIcons.phone),
              for (final community in communities)
                _source(community.id, community.name, AppIcons.community),
            ],
          ),
        ),
        Expanded(child: ranking),
      ],
    );
  }

  /// Crowns are only won against other members.
  Widget _crowns() {
    final communities = widget.communityStore.communities.toList();
    if (communities.isEmpty) {
      return const Padding(
        padding: EdgeInsets.all(Dimensions.doubleStandardSpacing),
        child: Text(AppText.crownsJoin),
      );
    }

    final community = communities.firstWhere(
      (community) => community.id == _crownsCommunityId,
      orElse: () => communities.first,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (communities.length > 1)
          Padding(
            padding: const EdgeInsets.all(Dimensions.standardSpacing),
            child: Wrap(
              spacing: Dimensions.standardSpacing,
              runSpacing: Dimensions.standardSpacing,
              children: [
                for (final other in communities)
                  InkWell(
                    onTap: () => setState(() => _crownsCommunityId = other.id),
                    child: StatsFilterChip(
                      label: other.name,
                      icon: AppIcons.community,
                      isActive: other.id == community.id,
                    ),
                  ),
              ],
            ),
          ),
        Expanded(
          child: CrownsTab(
            key: ValueKey(community.id),
            store: widget.communityStore,
            playsStore: widget.playsStore,
            communityId: community.id,
            isBusy: false,
            onRefresh: () => _loadCommunities(),
          ),
        ),
      ],
    );
  }

  Widget _source(String? communityId, String label, IconData icon) => InkWell(
        onTap: () => setState(() => _communityId = communityId),
        child: StatsFilterChip(
          label: label,
          icon: icon,
          isActive: _communityId == communityId,
        ),
      );

  /// There may be thousands of plays, so they are converted only when they have changed.
  PlayerStatisticsViewModel _viewModelOf(CommunityPlays plays) {
    if (!identical(plays, _convertedPlays)) {
      _convertedPlays = plays;
      _communityViewModel = PlayerStatisticsViewModel.shared(ConvertedSharedPlays(plays.plays));
    }

    return _communityViewModel!;
  }

  Future<void> _pickPlayer() async {
    final player = await Navigator.push<Player>(
      context,
      MaterialPageRoute<Player>(
        settings: const RouteSettings(name: SearchSelectionPage.playersPageRoute),
        builder: (_) => SearchSelectionPage<Player>(
          title: AppText.playersComparisonPickPlayer,
          searchHint: AppText.playerPageSearchHintText,
          items: widget.viewModel.playersWithPlays,
          nameOf: (player) => player.name ?? '',
          leadingOf: (player) => PlayerStatisticsAvatar(player: player),
        ),
      ),
    );
    if (player != null && mounted) {
      setState(() => _player = player);
    }
  }
}
