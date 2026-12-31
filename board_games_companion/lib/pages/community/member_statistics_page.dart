import 'package:flutter/material.dart';
import 'package:flutter_mobx/flutter_mobx.dart';

import '../../common/app_text.dart';
import '../../common/app_theme.dart';
import '../../common/dimensions.dart';
import '../../models/community/community_models.dart';
import '../../models/community/game_champion.dart';
import '../../models/community/shared_play.dart';
import '../../models/hive/player.dart';
import '../../models/play_stats_filter.dart';
import '../../stores/community_plays_store.dart';
import '../../utilities/shared_plays_converter.dart';
import '../../widgets/common/loading_indicator_widget.dart';
import '../../widgets/common/page_container.dart';
import '../../widgets/common/section_tab_bar.dart';
import '../../widgets/player/player_profile_statistics_section.dart';
import '../../widgets/player/player_title.dart';
import '../../widgets/player_statistics/statistics_card.dart';
import '../collections/friend_collection_tab.dart';
import '../player_statistics/player_statistics_view_model.dart';
import 'champion_widgets.dart';
import 'community_widgets.dart';

/// Statistics of a member, calculated from the plays that the members share.
class MemberStatisticsPage extends StatelessWidget {
  const MemberStatisticsPage({
    required this.playsStore,
    required this.user,
    this.communityId,
    this.hasCollection = true,
    this.opensCollection = false,
    super.key,
  });

  static const String pageRoute = '/memberStatistics';

  final CommunityPlaysStore playsStore;
  final CommunityUser user;

  /// All communities of the user when null.
  final String? communityId;

  /// The user finds their own games elsewhere.
  final bool hasCollection;
  final bool opensCollection;

  @override
  Widget build(BuildContext context) => DefaultTabController(
        length: PlayerStatisticsPart.values.length + (hasCollection ? 1 : 0),
        initialIndex: hasCollection && !opensCollection ? 1 : 0,
        child: Scaffold(
          appBar: AppBar(
            title: PlayerTitle(
              title: user.name,
              avatars: [CommunityUserAvatar(user: user, size: PlayerTitle.avatarSize)],
            ),
            bottom: SectionTabBar(
              titles: [
                if (hasCollection) AppText.collectionTab,
                for (final part in PlayerStatisticsPart.values) part.title,
              ],
            ),
          ),
          body: SafeArea(
            child: PageContainer(
              child: TabBarView(
                children: [
                  if (hasCollection) KeptTab(child: FriendCollectionTab.ofUser(user)),
                  for (final part in PlayerStatisticsPart.values)
                    KeptTab(
                      child: ListView(
                        children: [
                          MemberStatistics(
                            playsStore: playsStore,
                            userId: user.id,
                            communityId: communityId,
                            part: part,
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      );
}

class MemberStatistics extends StatefulWidget {
  const MemberStatistics({
    required this.playsStore,
    required this.userId,
    this.communityId,
    this.part,
    this.filter = const PlayStatsFilter(),
    super.key,
  });

  final CommunityPlaysStore playsStore;
  final String userId;
  final String? communityId;

  /// What to show, everything when null.
  final PlayerStatisticsPart? part;
  final PlayStatsFilter filter;

  @override
  State<MemberStatistics> createState() => _MemberStatisticsState();
}

class _MemberStatisticsState extends State<MemberStatistics> with CommunityActions {
  List<SharedPlay>? _convertedPlays;
  PlayerStatisticsViewModel? _viewModel;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load() async {
    final communityId = widget.communityId;
    final isOnOtherTab =
        widget.part != null && widget.part != PlayerStatisticsPart.overview;
    if (isOnOtherTab && _isLoaded) {
      // The first tab has just loaded them
      return;
    }
    if (mounted) {
      await run(
        () => communityId == null
            ? widget.playsStore.loadAll()
            : widget.playsStore.load(communityId),
      );
    }
  }

  bool get _isLoaded => widget.communityId == null
      ? widget.playsStore.isLoaded
      : widget.playsStore.of(widget.communityId!) != null;

  @override
  Widget build(BuildContext context) => Observer(
        builder: (_) {
          final playsStore = widget.playsStore;
          final communityId = widget.communityId;
          if (!_isLoaded) {
            return isBusy
                ? const Padding(
                    padding: EdgeInsets.all(Dimensions.doubleStandardSpacing),
                    child: LoadingIndicator(),
                  )
                : StatisticsCard(
                    title: AppText.memberStats,
                    children: [Text(AppText.memberStatsEmpty)],
                  );
          }

          final plays = communityId == null
              ? playsStore.allPlays.toList()
              : playsStore.of(communityId)!.plays;
          final viewModel = _viewModelOf(plays);
          final player = viewModel.player(widget.userId);
          final crowns = communityId == null
              ? const <GameChampion>[]
              : playsStore.crownsOfAllYears(communityId, widget.userId);
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (isBusy) const LinearProgressIndicator(),
              if (crowns.isNotEmpty &&
                  (widget.part ?? PlayerStatisticsPart.overview) == PlayerStatisticsPart.overview)
                CrownsCard(crowns: crowns, playsStore: playsStore),
              if (player == null)
                StatisticsCard(
                  title: AppText.memberStats,
                  children: [Text(AppText.memberStatsEmpty)],
                )
              else ...[
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: Dimensions.standardSpacing),
                  child: Text(
                    AppText.memberStatsHint,
                    style: AppTheme.theme.textTheme.titleMedium,
                  ),
                ),
                _statistics(viewModel, player),
              ],
            ],
          );
        },
      );

  Widget _statistics(PlayerStatisticsViewModel viewModel, Player player) =>
      PlayerProfileStatisticsSection(
        part: widget.part,
        filter: widget.filter,
        player: player,
        isElsewhere: true,
        source: viewModel,
        statistics: viewModel.statistics(player, widget.filter),
      );

  /// There may be thousands of plays, so they are converted only when they have changed.
  PlayerStatisticsViewModel _viewModelOf(List<SharedPlay> plays) {
    final convertedPlays = _convertedPlays;
    final isSame = convertedPlays != null &&
        convertedPlays.length == plays.length &&
        Iterable<int>.generate(plays.length)
            .every((index) => identical(plays[index], convertedPlays[index]));
    if (!isSame) {
      _convertedPlays = plays;
      _viewModel = PlayerStatisticsViewModel.shared(ConvertedSharedPlays(plays));
    }

    return _viewModel!;
  }
}
