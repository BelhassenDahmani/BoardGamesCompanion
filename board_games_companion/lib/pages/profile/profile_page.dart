import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_mobx/flutter_mobx.dart';
import 'package:sprintf/sprintf.dart';

import '../../common/app_colors.dart';
import '../../common/app_icons.dart';
import '../../common/app_text.dart';
import '../../common/app_theme.dart';
import '../../common/dimensions.dart';
import '../../models/community/community_models.dart';
import '../../models/hive/player.dart';
import '../../models/navigation/player_page_arguments.dart';
import '../../services/community_client.dart';
import '../../stores/community_plays_store.dart';
import '../../stores/community_store.dart';
import '../../stores/player_extras_store.dart';
import '../../widgets/common/app_icon.dart';
import '../../widgets/common/notification_bell.dart';
import '../../widgets/common/page_container.dart';
import '../../widgets/common/section_tab_bar.dart';
import '../../widgets/player/player_profile_statistics_section.dart';
import '../../widgets/player/player_statistics_tabs.dart';
import '../../widgets/player_statistics/player_statistics_row.dart';
import '../../widgets/player_statistics/search_selection_page.dart';
import '../../widgets/player_statistics/statistics_card.dart';
import '../community/champion_widgets.dart';
import '../community/community_details_page.dart';
import '../community/community_history_card.dart';
import '../community/community_page.dart';
import '../community/community_widgets.dart';
import '../community/game_table_row.dart';
import '../high_scores/high_scores_page.dart';
import '../player/player_page.dart';
import '../player_statistics/player_statistics_view_model.dart';
import '../settings/settings_page.dart';
import '../statistics/statistics_page.dart';

/// Everything about the user of the app: who they are, their next tables, crowns, communities
/// and statistics.
class ProfilePage extends StatefulWidget {
  const ProfilePage({
    required this.store,
    required this.playsStore,
    required this.extrasStore,
    required this.statisticsViewModel,
    super.key,
  });

  final CommunityStore store;
  final CommunityPlaysStore playsStore;
  final PlayerExtrasStore extrasStore;
  final PlayerStatisticsViewModel statisticsViewModel;

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage>
    with CommunityActions, AutomaticKeepAliveClientMixin, SingleTickerProviderStateMixin {
  static const double _avatarSize = 96;
  static const double _editIconSize = 18;
  static const double _logoSize = 40;

  final _scope = ValueNotifier<PlayerStatisticsScope?>(null);
  late final _tabController =
      TabController(length: PlayerStatisticsPart.values.length + 1, vsync: this);

  CommunityStore get _store => widget.store;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    if (_store.isSignedIn) {
      unawaited(_loadQuietly());
    }
  }

  @override
  void dispose() {
    _tabController.dispose();
    _scope.dispose();
    super.dispose();
  }

  /// The profile is also there without internet, so nobody needs to hear about it.
  Future<void> _loadQuietly() async {
    try {
      await _load();
    } on CommunityException {
      return;
    }
  }

  Future<void> _load() async {
    await _store.refresh();
    await widget.playsStore.loadAll();
  }

  Future<void> _refresh() async {
    if (_store.isSignedIn) {
      await run(() => _load());
    }
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(AppText.profilePageTitle, style: AppTheme.titleTextStyle),
        leading: IconButton(
          icon: const AppIcon(AppIcons.menu),
          onPressed: () => Scaffold.of(context).openDrawer(),
        ),
        actions: [
          IconButton(
            tooltip: AppText.statisticsPageTitle,
            icon: const AppIcon(AppIcons.statistics),
            onPressed: () => Navigator.pushNamed(context, StatisticsPage.pageRoute),
          ),
          IconButton(
            tooltip: AppText.settingsPageTitle,
            icon: const AppIcon(AppIcons.settings),
            onPressed: () => Navigator.pushNamed(context, SettingsPage.pageRoute),
          ),
          const NotificationBell(),
        ],
      ),
      body: PageContainer(
        child: Observer(
          builder: (context) {
            final me = widget.statisticsViewModel.me;
            return Column(
              children: [
                if (me != null)
                  SectionTabBar(
                    controller: _tabController,
                    titles: [
                      AppText.playerTabProfile,
                      for (final part in PlayerStatisticsPart.values) part.title,
                    ],
                  ),
                if (isBusy) const LinearProgressIndicator(),
                Expanded(
                  child: TabBarView(
                    controller: _tabController,
                    physics: me == null ? const NeverScrollableScrollPhysics() : null,
                    children: [
                      _tab([
                        if (me != null || _store.me != null) _header(me),
                        if (me == null) _whoAmI(),
                        CommunityHistoryCard(playsStore: widget.playsStore),
                        Padding(
                          padding:
                              const EdgeInsets.symmetric(horizontal: Dimensions.standardSpacing),
                          child: HighScoresRow(
                            store: _store,
                            playsStore: widget.playsStore,
                            phoneViewModel: () => widget.statisticsViewModel,
                            isMine: true,
                          ),
                        ),
                        ..._community(),
                      ]),
                      for (final part in PlayerStatisticsPart.values)
                        _tab([
                          if (me != null) ...[
                            if (part == PlayerStatisticsPart.activity) _review(),
                            PlayerStatisticsTabs(
                              viewModel: widget.statisticsViewModel,
                              player: me,
                              playsStore: widget.playsStore,
                              part: part,
                              scope: _scope,
                            ),
                          ],
                        ]),
                    ],
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _tab(List<Widget> children) => KeptTab(
        child: RefreshIndicator(
          onRefresh: () => _refresh(),
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            children: children,
          ),
        ),
      );

  Widget _review() => Padding(
        padding: const EdgeInsets.fromLTRB(
          Dimensions.standardSpacing,
          Dimensions.standardSpacing,
          Dimensions.standardSpacing,
          0,
        ),
        child: PlayerStatisticsRow(
          leading: const AppIcon(AppIcons.statistics),
          title: AppText.statisticsAll,
          subtitle: AppText.profileReviewHint,
          hasSeparator: false,
          onTap: () => Navigator.pushNamed(context, StatisticsPage.pageRoute),
        ),
      );

  Widget _header(Player? me) {
    final username = _store.me?.username;
    final name = _store.me?.displayName ?? me?.name ?? username ?? '';
    return Padding(
      padding: const EdgeInsets.all(Dimensions.doubleStandardSpacing),
      child: Column(
        children: [
          if (me != null)
            PlayerStatisticsAvatar(player: me, size: _avatarSize)
          else if (_store.me != null)
            CommunityUserAvatar(user: _store.me!, size: _avatarSize),
          const SizedBox(height: Dimensions.standardSpacing),
          InkWell(
            onTap: isBusy ? null : () => _rename(name),
            child: Padding(
              padding: const EdgeInsets.all(Dimensions.halfStandardSpacing),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Flexible(
                    child: Text(
                      name,
                      style: AppTheme.titleTextStyle,
                      textAlign: TextAlign.center,
                    ),
                  ),
                  const SizedBox(width: Dimensions.standardSpacing),
                  const AppIcon(AppIcons.edit, color: AppColors.accentColor, size: _editIconSize),
                ],
              ),
            ),
          ),
          if (username != null)
            Text(
              '@$username',
              style: AppTheme.theme.textTheme.bodyLarge?.copyWith(color: AppColors.accentColor),
            ),
          if (me?.bggName?.isNotEmpty ?? false)
            Text(
              sprintf(AppText.profileBggFormat, [me!.bggName]),
              style: AppTheme.theme.textTheme.titleMedium,
            ),
          if (me != null && _store.me != null)
            Text(
              AppText.profileSeenHint,
              style: AppTheme.theme.textTheme.titleMedium,
              textAlign: TextAlign.center,
            ),
          if (me != null)
            CommunityTextButton(
              title: AppText.profileEdit,
              onPressed: () => Navigator.pushNamed(
                context,
                PlayerPage.pageRoute,
                arguments: PlayerPageArguments(player: me),
              ),
            ),
        ],
      ),
    );
  }

  Future<void> _rename(String name) async {
    final newName = await askForText(
      AppText.profileRename,
      AppText.profileName,
      initialText: name,
      notice: _store.me == null
          ? null
          : sprintf(AppText.profileRenameNoticeFormat, [_store.me!.username]),
    );
    if (newName != null && newName != name && mounted) {
      await run(() => widget.playsStore.rename(newName));
    }
  }

  Widget _whoAmI() => StatisticsCard(
        title: AppText.profileWhoAmI,
        children: [
          Text(AppText.profileWhoAmIHint),
          if (widget.playsStore.players.isNotEmpty)
            PlayerStatisticsRow(
              leading: const AppIcon(AppIcons.thatIsMe),
              title: AppText.profilePickPlayer,
              onTap: () => _pickMe(),
            ),
          PlayerStatisticsRow(
            leading: const AppIcon(AppIcons.invite),
            title: AppText.profileNewPlayer,
            subtitle: AppText.profileNewPlayerHint,
            hasSeparator: false,
            onTap: () => Navigator.pushNamed(
              context,
              PlayerPage.pageRoute,
              arguments: const PlayerPageArguments(),
            ),
          ),
        ],
      );

  Future<void> _pickMe() async {
    final player = await Navigator.push<Player>(
      context,
      MaterialPageRoute<Player>(
        settings: const RouteSettings(name: SearchSelectionPage.playersPageRoute),
        builder: (_) => SearchSelectionPage<Player>(
          title: AppText.profileWhoAmI,
          searchHint: AppText.playerPageSearchHintText,
          items: widget.playsStore.players,
          nameOf: (player) => player.name ?? '',
          leadingOf: (player) => PlayerStatisticsAvatar(player: player),
        ),
      ),
    );
    if (player != null) {
      await widget.extrasStore.setMyPlayerId(player.id);
    }
  }

  List<Widget> _community() {
    final me = _store.me;
    if (!_store.isSignedIn || me == null) {
      return [
        StatisticsCard(
          title: AppText.communityPageTitle,
          children: [
            Text(AppText.communityIntro),
            PlayerStatisticsRow(
              leading: const AppIcon(AppIcons.signIn),
              title: _store.isSignedIn ? AppText.homeCommunityJoin : AppText.profileSignIn,
              hasSeparator: false,
              onTap: () => _openCommunity(),
            ),
          ],
        ),
      ];
    }

    final now = DateTime.now();
    final tables = _store.tables.where((table) => !table.isOver(now)).toList();
    final myTables = tables.where((table) {
      final status = table.statusOf(me.id);
      return status == TablePlayerStatus.joined || status == TablePlayerStatus.waiting;
    }).toList();
    final numberOfInvitations = _store.invites.length +
        _store.friendships
            .where((friendship) => !friendship.isAccepted && !friendship.isSentByMe)
            .length +
        tables.where((table) => table.statusOf(me.id) == TablePlayerStatus.invited).length;
    final crowns = widget.playsStore.allCrownsOf(me.id);

    return [
      if (myTables.isNotEmpty)
        StatisticsCard(
          title: AppText.communityMyTables,
          count: myTables.length,
          children: [
            for (final table in myTables)
              GameTableRow(table: table, store: _store, hasCommunityName: true),
          ],
        ),
      if (crowns.isNotEmpty) CrownsCard(crowns: crowns, playsStore: widget.playsStore),
      StatisticsCard(
        title: AppText.communityMine,
        count: _store.communities.length,
        children: [
          for (final community in _store.communities)
            PlayerStatisticsRow(
              leading: CommunityPicture(
                pictureId: community.pictureId,
                name: community.name,
                size: _logoSize,
                isRound: false,
              ),
              title: community.name,
              onTap: () => Navigator.pushNamed(
                context,
                CommunityDetailsPage.pageRoute,
                arguments: community.id,
              ),
            ),
          PlayerStatisticsRow(
            leading: const AppIcon(AppIcons.account),
            title: AppText.profileAccount,
            subtitle: numberOfInvitations == 0
                ? null
                : '${AppText.communityInvitations}: $numberOfInvitations',
            hasSeparator: false,
            onTap: () => _openCommunity(),
          ),
        ],
      ),
    ];
  }

  void _openCommunity() => Navigator.pushNamed(context, CommunityPage.pageRoute);
}
