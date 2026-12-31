import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_mobx/flutter_mobx.dart';
import 'package:sprintf/sprintf.dart';

import '../../common/app_colors.dart';
import '../../common/app_icons.dart';
import '../../common/app_text.dart';
import '../../common/app_theme.dart';
import '../../common/dimensions.dart';
import '../../extensions/string_extensions.dart';
import '../../models/community/community_models.dart';
import '../../models/community/game_champion.dart';
import '../../models/hive/player.dart';
import '../../models/home_community.dart';
import '../../models/navigation/play_now_arguments.dart';
import '../../models/play_search.dart';
import '../../stores/board_games_store.dart';
import '../../stores/community_media_store.dart';
import '../../stores/community_plays_store.dart';
import '../../stores/community_store.dart';
import '../../stores/playthroughs_store.dart';
import '../../utilities/community_expansions.dart';
import '../../widgets/board_games/games_sliver.dart';
import '../../widgets/common/app_icon.dart';
import '../../widgets/common/app_menu.dart';
import '../../widgets/common/bgc_search_field.dart';
import '../../widgets/common/default_icon.dart';
import '../../widgets/common/elevated_icon_button.dart';
import '../../widgets/common/loading_indicator_widget.dart';
import '../../widgets/common/notification_bell.dart';
import '../../widgets/common/page_container.dart';
import '../../widgets/common/section_tab_bar.dart';
import '../../widgets/player_statistics/play_stats_filter_bar.dart';
import '../../widgets/player_statistics/player_statistics_row.dart';
import '../../widgets/player_statistics/search_selection_page.dart';
import '../../widgets/player_statistics/statistics_card.dart';
import '../../widgets/playthrough/unfinished_plays_card.dart';
import '../home/home_page.dart';
import 'champion_widgets.dart';
import 'community_header.dart';
import 'community_history_card.dart';
import 'community_owner_actions.dart';
import 'community_plays_tab.dart';
import 'community_settings_page.dart';
import 'community_statistics_card.dart';
import 'community_stats_tab.dart';
import 'community_widgets.dart';
import 'crowns_tab.dart';
import 'game_comparison_page.dart';
import 'game_statistics_page.dart';
import 'game_table_form_page.dart';
import 'game_table_row.dart';
import 'guides_tab.dart';
import 'member_statistics_page.dart';
import 'photos_tab.dart';
import 'community_setup.dart';

enum _GamesSort { name, owners, shortest }

enum _TablesSort { date, seats }

/// The tables, games and members of one community.
class CommunityDetailsPage extends StatefulWidget {
  const CommunityDetailsPage({
    required this.store,
    required this.playsStore,
    required this.mediaStore,
    required this.communityId,
    this.playthroughsStore,
    this.boardGamesStore,
    this.isHome = false,
    super.key,
  });

  static const String pageRoute = '/communityDetails';

  final CommunityStore store;
  final CommunityPlaysStore playsStore;
  final CommunityMediaStore mediaStore;
  final String communityId;

  /// Set to point out plays that aren't finished.
  final PlaythroughsStore? playthroughsStore;
  final BoardGamesStore? boardGamesStore;

  /// Whether it's a part of the home page, which has the menu and no page to go back to.
  final bool isHome;

  @override
  State<CommunityDetailsPage> createState() => _CommunityDetailsPageState();
}

class _CommunityDetailsPageState extends State<CommunityDetailsPage>
    with CommunityActions, CommunityOwnerActions, WidgetsBindingObserver {
  static List<String> get _tabs => [
    AppText.communityGames,
    AppText.communityTables,
    AppText.communityPlays,
    AppText.championCrowns,
    AppText.communityStats,
    AppText.communityPhotos,
    AppText.communityGuides,
    AppText.communityMembers,
  ];
  static const int _maxNumberOfPlayers = 12;
  static const String _noChampion = '-';
  static const double _menuPictureSize = 88;
  static const List<int> _timeLimits = [30, 60, 90, 120, 180];

  final _tablesSearchController = TextEditingController();
  final _gamesSearchController = TextEditingController();
  final _membersSearchController = TextEditingController();

  bool _isPast = false;
  bool _isOnlyFree = false;
  bool _isOnlyVotes = false;
  bool _isOnlyJoined = false;
  _TablesSort _tablesSort = _TablesSort.date;

  int _numberOfPlayers = 0;
  int _maxMinutes = 0;
  String _ownerId = '';
  String _championId = '';
  bool _isOnlyNotMine = false;
  bool _hasExpansions = false;
  _GamesSort _gamesSort = _GamesSort.name;

  @override
  CommunityStore get store => widget.store;

  CommunityStore get _store => widget.store;
  String get _id => widget.communityId;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance
      ..addObserver(this)
      ..addPostFrameCallback((_) => _refresh());
  }

  /// The page may stay open for days when it's the home page.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(widget.playsStore.refreshIfOld(_id));
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _tablesSearchController.dispose();
    _gamesSearchController.dispose();
    _membersSearchController.dispose();
    super.dispose();
  }

  Future<void> _refresh() async {
    if (mounted) {
      await run(() async {
        await _store.loadCommunity(_id);
        // The crowns of the games
        await widget.playsStore.load(_id);
      });
      await _askAboutPlays();
    }
  }

  Future<void> _showLogoMenu(Community community) async {
    final action = await _choose(
      community.name,
      [
        MenuOption(
          value: () => changeLogo(_id),
          title: community.pictureId == null
              ? AppText.communityAddLogo
              : AppText.communityChangeLogo,
          icon: AppIcons.photo,
        ),
        MenuOption(
          value: () => rename(community),
          title: AppText.communityRename,
          icon: AppIcons.edit,
        ),
        if (community.pictureId != null)
          MenuOption(
            value: () => removeLogo(_id),
            title: AppText.communityRemoveLogo,
            icon: AppIcons.delete,
            isDangerous: true,
          ),
      ],
      header: const PhotosNotice(),
    );
    if (mounted) {
      await action?.call();
    }
  }

  /// Members from before the question existed get it here.
  Future<void> _askAboutPlays() async {
    final community = _store.community(_id);
    if (!mounted ||
        community == null ||
        !needsPlaysQuestion(community) ||
        !(ModalRoute.of(context)?.isCurrent ?? false)) {
      return;
    }

    final sharing = await askWhatToShare(context, community);
    if (sharing != null && mounted) {
      await run(() => widget.playsStore.setSharing(_id, sharing));
    }
  }

  @override
  Widget build(BuildContext context) => Observer(
        builder: (context) {
          final community = _store.community(_id);
          final details = _store.details(_id);
          final numberOfCrowns = widget.playsStore.of(_id)?.champions.values.toSet().length ?? 0;
          return DefaultTabController(
            length: _tabs.length,
            child: Scaffold(
              body: SafeArea(
                child: PageContainer(
                  child: NestedScrollView(
                    headerSliverBuilder: (headerContext, _) => [
                      SliverOverlapAbsorber(
                        handle: NestedScrollView.sliverOverlapAbsorberHandleFor(headerContext),
                        sliver: CommunityHeader(
                        community: community,
                        subtitle: details == null
                            ? ''
                            : sprintf(AppText.communityHeaderFormat, [
                                details.members.length,
                                details.games.where((game) => !game.isExpansion).length,
                                numberOfCrowns,
                              ]),
                        onLogoTap: community == null || community.ownerId != _store.me?.id
                            ? null
                            : () => _showLogoMenu(community),
                        leading: widget.isHome
                            ? IconButton(
                                icon: const AppIcon(AppIcons.menu),
                                onPressed: () => Scaffold.of(context).openDrawer(),
                              )
                            : null,
                        actions: [
                          if (community != null) ...[
                            _homeButton(),
                            IconButton(
                              icon: const AppIcon(
                                AppIcons.settings,
                                color: AppColors.secondaryTextColor,
                              ),
                              tooltip: AppText.communitySettings,
                              onPressed: () => _openSettings(),
                            ),
                          ],
                          if (widget.isHome) const NotificationBell(),
                        ],
                        tabs: SectionTabBar(titles: _tabs),
                      ),
                      ),
                    ],
                    body: community == null
                        ? (_store.isLoaded ? _closed() : _loading())
                        : details == null
                            ? _loading()
                            : BelowHeader(
                                child: Builder(
                                  // Below the controller of the tabs
                                  builder: (context) => Observer(
                                    builder: (_) => TabBarView(
                                      children: _tabViews(context, community, details),
                                    ),
                                  ),
                                ),
                              ),
                  ),
                ),
              ),
            ),
          );
        },
      );

  /// The page below everything that is opened from here.
  String get _route =>
      widget.isHome ? HomePage.pageRoute : CommunityDetailsPage.pageRoute;

  /// In the order of [_tabs].
  List<Widget> _tabViews(
    BuildContext context,
    Community community,
    CommunityDetails details,
  ) =>
      [
        _games(context, details),
        _list(_tables(context, details)),
        CommunityPlaysTab(
          store: _store,
          playsStore: widget.playsStore,
          communityId: _id,
          goBackPageRoute: _route,
          isBusy: isBusy,
          onRefresh: () => _refresh(),
          header: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (widget.playthroughsStore != null && widget.boardGamesStore != null)
                UnfinishedPlaysCard(
                  playthroughsStore: widget.playthroughsStore!,
                  boardGamesStore: widget.boardGamesStore!,
                  goBackPageRoute: _route,
                ),
              CommunityHistoryCard(playsStore: widget.playsStore, canHide: true),
            ],
          ),
        ),
        CrownsTab(
          store: _store,
          playsStore: widget.playsStore,
          communityId: _id,
          isBusy: isBusy,
          onRefresh: () => _refresh(),
        ),
        CommunityStatsTab(
          store: _store,
          playsStore: widget.playsStore,
          communityId: _id,
          isBusy: isBusy,
          onRefresh: () => _refresh(),
          setup: _setup(context),
        ),
        PhotosTab(
          store: _store,
          mediaStore: widget.mediaStore,
          communityId: _id,
        ),
        GuidesTab(
          store: _store,
          mediaStore: widget.mediaStore,
          communityId: _id,
        ),
        _list(_members(community, details)),
      ];

  Future<void> _openSettings() => Navigator.push<void>(
        context,
        MaterialPageRoute<void>(
          settings: const RouteSettings(name: CommunitySettingsPage.pageRoute),
          builder: (_) => CommunitySettingsPage(
            store: _store,
            playsStore: widget.playsStore,
            mediaStore: widget.mediaStore,
            communityId: _id,
          ),
        ),
      );

  Widget _homeButton() => ValueListenableBuilder<String?>(
        valueListenable: homeCommunityId,
        builder: (_, homeId, __) {
          final isHome = homeId == _id;
          return IconButton(
            icon: AppIcon(
              isHome ? AppIcons.home : AppIcons.homeOutlined,
              color: isHome ? AppColors.accentColor : AppColors.secondaryTextColor,
            ),
            tooltip: AppText.homeCommunityOption,
            onPressed: () => _setHome(isHome: !isHome),
          );
        },
      );

  void _setHome({required bool isHome}) {
    homeCommunityId.value = isHome ? _id : null;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      margin: Dimensions.snackbarMargin,
      behavior: SnackBarBehavior.floating,
      content: Text(isHome ? AppText.homeCommunityOn : AppText.homeCommunityOff),
    ));
  }

  Widget _closed() => Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(AppText.communityClosed),
            if (widget.isHome)
              CommunityTextButton(
                title: AppText.homeCommunityLeave,
                onPressed: () => homeCommunityId.value = null,
              ),
          ],
        ),
      );

  Widget _loading() => isBusy
      ? const LoadingIndicator()
      : Center(
          child: ElevatedIconButton(
            title: AppText.communityRetry,
            icon: const DefaultIcon(AppIcons.refresh),
            onPressed: () => _refresh(),
          ),
        );

  Widget _list(List<Widget> children, {Widget? sliver}) => CommunityScrollView(
        isBusy: isBusy,
        onRefresh: () => _refresh(),
        sliver: sliver,
        children: children,
      );

  Widget _padded(Widget child) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: Dimensions.standardSpacing),
        child: child,
      );

  // ------------------------------------------------------------------ tables

  List<Widget> _tables(BuildContext context, CommunityDetails details) {
    final now = DateTime.now();
    final myId = _store.me?.id;
    final tables = details.tables.where((table) {
      final status = table.statusOf(myId);
      return table.isOver(now) == _isPast &&
          (!_isOnlyFree || table.freeSeats > 0) &&
          (!_isOnlyVotes || table.options.isNotEmpty) &&
          (!_isOnlyJoined ||
              status == TablePlayerStatus.joined ||
              status == TablePlayerStatus.waiting) &&
          matchesSearchQuery(
            [
              table.gameName,
              table.location,
              ...table.players.map((player) => player.user.name),
            ].join(' '),
            _tablesSearchController.text,
          );
    }).toList();
    if (_tablesSort == _TablesSort.seats) {
      tables.sort((table, otherTable) => otherTable.freeSeats.compareTo(table.freeSeats));
    } else if (_isPast) {
      tables.sort((table, otherTable) => otherTable.startsAt.compareTo(table.startsAt));
    }

    return [
      Padding(
        padding: const EdgeInsets.only(top: Dimensions.standardSpacing),
        child: Center(
          child: ElevatedIconButton(
            title: AppText.communityNewTable,
            icon: const DefaultIcon(AppIcons.add),
            onPressed: () => _plan(context),
          ),
        ),
      ),
      SearchFilters(
        controller: _tablesSearchController,
        hintText: AppText.communitySearchTables,
        onChanged: (_) => setState(() {}),
        filters: CommunityFilters(
        children: [
          StatsFilterMenu<bool>(
            value: _isPast,
            label: _isPast ? AppText.communityPast : AppText.communityUpcoming,
            isActive: _isPast,
            options: {false: AppText.communityUpcoming, true: AppText.communityPast},
            onSelected: (isPast) => setState(() => _isPast = isPast),
          ),
          CommunityToggle(
            label: AppText.communityFreeSeats,
            isActive: _isOnlyFree,
            onChanged: (isActive) => setState(() => _isOnlyFree = isActive),
          ),
          CommunityToggle(
            label: AppText.communityJoined,
            isActive: _isOnlyJoined,
            onChanged: (isActive) => setState(() => _isOnlyJoined = isActive),
          ),
          CommunityToggle(
            label: AppText.tableVoteFilter,
            isActive: _isOnlyVotes,
            onChanged: (isActive) => setState(() => _isOnlyVotes = isActive),
          ),
          StatsFilterMenu<_TablesSort>(
            value: _tablesSort,
            label: _tablesSortLabel(_tablesSort),
            options: {for (final sort in _TablesSort.values) sort: _tablesSortLabel(sort)},
            onSelected: (sort) => setState(() => _tablesSort = sort),
          ),
        ],
      ),
      ),
      const SizedBox(height: Dimensions.standardSpacing),
      if (tables.isEmpty) _padded(Text(AppText.communityNoTables)),
      for (final table in tables) _padded(GameTableRow(table: table, store: _store)),
    ];
  }

  String _tablesSortLabel(_TablesSort sort) => switch (sort) {
        _TablesSort.date => AppText.communitySortDate,
        _TablesSort.seats => AppText.communitySortSeats,
      };

  Future<void> _plan(BuildContext context, [CommunityGame? game]) => Navigator.pushNamed(
        context,
        GameTableFormPage.pageRoute,
        arguments: GameTableFormArguments(communityId: _id, game: game),
      );

  // ------------------------------------------------------------------ games

  Widget _setup(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          CommunitySetupCard(
            store: _store,
            playsStore: widget.playsStore,
            communityId: _id,
            onShowMembers: () =>
                DefaultTabController.of(context).animateTo(_tabs.indexOf(AppText.communityMembers)),
          ),
          CommunityHistoryCard(playsStore: widget.playsStore, canHide: true),
        ],
      );

  Map<String, List<CommunityGame>> _expansions(Iterable<CommunityGame> games) =>
      expansionsByBaseGame(games, widget.boardGamesStore?.allBoardGamesMap ?? const {});

  Widget _games(BuildContext context, CommunityDetails details) {
    final me = _store.me;
    final expansions = _expansions(details.games);
    GameChampion? championOf(CommunityGame game) =>
        widget.playsStore.championOf(_id, game.name);
    final games = details.games
        .where((game) =>
            (_numberOfPlayers == 0 || game.isFor(_numberOfPlayers)) &&
            (_maxMinutes == 0 || (game.minutes ?? 0) <= _maxMinutes) &&
            (_ownerId.isEmpty || game.owners.any((owner) => owner.id == _ownerId)) &&
            (_championId.isEmpty ||
                (championOf(game)?.user.id ?? _noChampion) == _championId) &&
            (!_isOnlyNotMine || !game.owners.contains(me)) &&
            (_hasExpansions || !game.isExpansion) &&
            matchesSearchQuery(
              '${game.name} ${game.owners.map((owner) => owner.name).join(' ')}',
              _gamesSearchController.text,
            ))
        .toList();
    int compareNames(CommunityGame game, CommunityGame otherGame) =>
        game.name.toLowerCase().compareTo(otherGame.name.toLowerCase());
    int byThenName(int comparison, CommunityGame game, CommunityGame otherGame) =>
        comparison != 0 ? comparison : compareNames(game, otherGame);
    const unknownMinutes = 1 << 30;
    games.sort((game, otherGame) => switch (_gamesSort) {
          _GamesSort.name => compareNames(game, otherGame),
          _GamesSort.owners => byThenName(
              otherGame.owners.length.compareTo(game.owners.length), game, otherGame),
          _GamesSort.shortest => byThenName(
              (game.minutes ?? unknownMinutes).compareTo(otherGame.minutes ?? unknownMinutes),
              game,
              otherGame,
            ),
        });
    final championLabels = {
      '': AppText.championAnyone,
      _noChampion: AppText.championNobody,
      for (final member in details.members)
        if (widget.playsStore.crownsOf(_id, member.id).isNotEmpty) member.id: member.name,
    };
    final ownerName = [
      for (final member in details.members)
        if (member.id == _ownerId) member.name,
    ];

    final children = [
      _setup(context),
      SearchFilters(
        controller: _gamesSearchController,
        hintText: AppText.playerGamesSearchHint,
        onChanged: (_) => setState(() {}),
        filters: CommunityFilters(
        children: [
          StatsFilterMenu<int>(
            value: _numberOfPlayers,
            label: _playersLabel(_numberOfPlayers),
            isActive: _numberOfPlayers > 0,
            options: {
              for (var count = 0; count <= _maxNumberOfPlayers; count++)
                count: _playersLabel(count),
            },
            onSelected: (count) => setState(() => _numberOfPlayers = count),
          ),
          StatsFilterMenu<int>(
            value: _maxMinutes,
            label: _timeLabel(_maxMinutes),
            isActive: _maxMinutes > 0,
            options: {
              for (final minutes in [0, ..._timeLimits]) minutes: _timeLabel(minutes),
            },
            onSelected: (minutes) => setState(() => _maxMinutes = minutes),
          ),
          StatsFilterMenu<String>(
            value: _ownerId,
            label: ownerName.isEmpty ? AppText.communityAnyOwner : ownerName.first,
            isActive: _ownerId.isNotEmpty,
            options: {
              '': AppText.communityAnyOwner,
              for (final member in details.members) member.id: member.name,
            },
            onSelected: (ownerId) => setState(() => _ownerId = ownerId),
          ),
          StatsFilterMenu<String>(
            value: _championId,
            label: championLabels[_championId] ?? AppText.championAnyone,
            isActive: _championId.isNotEmpty,
            options: championLabels,
            onSelected: (championId) => setState(() => _championId = championId),
          ),
          CommunityToggle(
            label: AppText.communityNotMine,
            isActive: _isOnlyNotMine,
            onChanged: (isActive) => setState(() => _isOnlyNotMine = isActive),
          ),
          CommunityToggle(
            label: AppText.communityShowExpansions,
            isActive: _hasExpansions,
            onChanged: (isActive) => setState(() => _hasExpansions = isActive),
          ),
          StatsFilterMenu<_GamesSort>(
            value: _gamesSort,
            label: _gamesSortLabel(_gamesSort),
            options: {for (final sort in _GamesSort.values) sort: _gamesSortLabel(sort)},
            onSelected: (sort) => setState(() => _gamesSort = sort),
          ),
          const GamesLayoutMenu(),
        ],
      ),
      ),
      Padding(
        padding: const EdgeInsets.all(Dimensions.standardSpacing),
        child: Text(
          games.isEmpty ? AppText.communityNoGames : '${AppText.communityGames}: ${games.length}',
          style: AppTheme.theme.textTheme.displaySmall,
        ),
      ),
    ];
    return _list(
      children,
      sliver: GamesSliver(
        games: [
          for (final game in games)
            GameEntry(
              id: game.id,
              name: game.name,
              imageUrl: game.imageUrl,
              details: [
                game.owners.map((owner) => owner.name).join(', '),
                _describe(game),
              ].where((text) => text.isNotEmpty).join('\n'),
              value: championOf(game) == null ? '' : formatChampion(championOf(game)!),
              badge: championOf(game) == null
                  ? null
                  : CrownedAvatar(
                      user: _store.user(championOf(game)!.user.id) ?? championOf(game)!.user,
                    ),
              hasBadgeBox: false,
              numberOfExpansions: expansions[game.id]?.length ?? 0,
              onTap: () => _showGame(game),
            ),
        ],
      ),
    );
  }

  Future<void> _showGame(CommunityGame game) async {
    final champion = widget.playsStore.championOf(_id, game.name);
    final expansions = _expansions(_store.details(_id)?.games ?? const [])[game.id] ?? const [];
    final action = await _choose(
      game.name,
      picture: GamePhoto(id: game.id, imageUrl: game.imageUrl, size: _menuPictureSize),
      header: champion == null && expansions.isEmpty
          ? null
          : Column(
              children: [
                if (champion != null)
                  ChampionRow(champion: champion, playsStore: widget.playsStore),
                for (final expansion in expansions)
                  PlayerStatisticsRow(
                    leading: GamePhoto(id: expansion.id, imageUrl: expansion.imageUrl),
                    title: expansion.name,
                    subtitle: sprintf(AppText.logGameOwnersFormat, [
                      expansion.owners.map((owner) => owner.name).join(', '),
                    ]),
                  ),
              ],
            ),
      [
        MenuOption(
          value: () => _play(game),
          title: AppText.communityPlayGame,
          icon: AppIcons.play,
        ),
        MenuOption(
          value: () => _plan(context, game),
          title: AppText.communityNewTable,
          icon: AppIcons.table,
        ),
        MenuOption(
          value: () => openGameStatistics(
            context,
            store: _store,
            playsStore: widget.playsStore,
            communityId: _id,
            gameName: game.name,
          ),
          title: AppText.gameMyStats,
          icon: AppIcons.statistics,
        ),
        MenuOption(
          value: () => _showMedia(
            game,
            AppText.communityPlays,
            CommunityPlaysTab(
              store: _store,
              playsStore: widget.playsStore,
              communityId: _id,
              goBackPageRoute: _route,
              isBusy: false,
              onRefresh: () => _refresh(),
              initialSearch: PlaySearch(query: game.name),
            ),
          ),
          title: AppText.communityPlays,
          icon: AppIcons.history,
        ),
        MenuOption(
          value: () => openGameComparison(
            context,
            store: _store,
            playsStore: widget.playsStore,
            communityId: _id,
            gameName: game.name,
          ),
          title: AppText.gameCompare,
          icon: AppIcons.compare,
        ),
        MenuOption(
          value: () => _showMedia(
            game,
            AppText.communityGuides,
            GuidesTab(
              store: _store,
              mediaStore: widget.mediaStore,
              communityId: _id,
              initialSearch: game.name,
            ),
          ),
          title: AppText.communityGuides,
          icon: AppIcons.video,
        ),
        MenuOption(
          value: () => _showMedia(
            game,
            AppText.communityPhotos,
            PhotosTab(
              store: _store,
              mediaStore: widget.mediaStore,
              communityId: _id,
              initialSearch: game.name,
            ),
          ),
          title: AppText.communityPhotos,
          icon: AppIcons.photos,
        ),
      ],
    );
    if (mounted) {
      await action?.call();
    }
  }

  /// Opens the page to log a play, whoever owns the game.
  Future<void> _play(CommunityGame game) async {
    final boardGame = await widget.playsStore.gameToPlay(game);
    if (mounted) {
      await Navigator.pushNamed(
        context,
        PlayNowArguments.route,
        arguments: PlayNowArguments(boardGame: boardGame),
      );
    }
  }

  Future<void> _showMedia(CommunityGame game, String title, Widget list) => Navigator.push<void>(
        context,
        MaterialPageRoute<void>(
          settings: const RouteSettings(name: '/communityGame'),
          builder: (_) => Scaffold(
            appBar: AppBar(title: Text(title, style: AppTheme.titleTextStyle)),
            body: SafeArea(child: PageContainer(child: list)),
          ),
        ),
      );

  /// Returns what the user wants to do, null when they go back.
  Future<Future<void> Function()?> _choose(
    String title,
    List<MenuOption<Future<void> Function()>> options, {
    Widget? picture,
    Widget? header,
  }) =>
      showAppMenu(context, title: title, options: options, picture: picture, header: header);

  String _describe(CommunityGame game) => [
        if (game.minPlayers != null && game.maxPlayers != null)
          sprintf(AppText.playStatsFilterPlayersTextFormat, [
            game.minPlayers == game.maxPlayers
                ? '${game.minPlayers}'
                : '${game.minPlayers}-${game.maxPlayers}',
          ]),
        if (game.minutes != null) sprintf(AppText.communityMinutesFormat, [game.minutes]),
      ].join(', ');

  String _playersLabel(int count) => count == 0
      ? AppText.communityAnyPlayers
      : sprintf(AppText.playStatsFilterPlayersTextFormat, ['$count']);

  String _timeLabel(int minutes) => minutes == 0
      ? AppText.suggestionsAnyTime
      : sprintf(
          AppText.suggestionsMaxTimeFormat,
          [sprintf(AppText.communityMinutesFormat, [minutes])],
        );

  String _gamesSortLabel(_GamesSort sort) => switch (sort) {
        _GamesSort.name => AppText.playerGamesSortByName,
        _GamesSort.owners => AppText.communitySortOwners,
        _GamesSort.shortest => AppText.suggestionsSortShortest,
      };

  // ------------------------------------------------------------------ members

  List<Widget> _members(Community community, CommunityDetails details) {
    final myId = _store.me?.id;
    final isMine = community.ownerId == myId;
    bool isFound(CommunityUser user) =>
        matchesSearchQuery('${user.name} ${user.username}', _membersSearchController.text);

    return [
      BgcSearchField(
        controller: _membersSearchController,
        hintText: AppText.communitySearchMembers,
        onChanged: (_) => setState(() {}),
      ),
      StatisticsCard(
        title: AppText.communityMembers,
        count: details.members.length,
        children: [
          for (final member in details.members.where((member) => isFound(member)))
            PlayerStatisticsRow(
              leading: Badge(
                isLabelVisible: widget.playsStore.playerOf(member) == null,
                backgroundColor: AppColors.redColor,
                label: const Text('?'),
                child: CommunityUserAvatar(user: member),
              ),
              title: member.name,
              subtitle: [
                if (member.hasDisplayName) '@${member.username}',
                if (member.id == community.ownerId) AppText.communityOwner,
                if (member.id == myId) AppText.communityYou,
                if (widget.playsStore.playerOf(member) == null)
                  AppText.memberNotLinked
                else
                  sprintf(
                    AppText.memberOnThisPhoneFormat,
                    [widget.playsStore.playerOf(member)!.name ?? ''],
                  ),
              ].join(', '),
              value: switch (widget.playsStore.crownsOf(_id, member.id).length) {
                0 => '',
                1 => AppText.championOneCrown,
                final count => sprintf(AppText.championCrownsFormat, [count]),
              },
              onTap: () => _showMember(member, canManage: isMine && member.id != myId),
            ),
          for (final user in details.invited.where((user) => isFound(user)))
            PlayerStatisticsRow(
              leading: CommunityUserAvatar(user: user),
              title: user.name,
              subtitle: AppText.communityInvited,
            ),
          PlayerStatisticsRow(
            title: AppText.communityInviteFriend,
            leading: const AppIcon(AppIcons.inviteFriend),
            onTap: () => _inviteFriend(details),
          ),
          PlayerStatisticsRow(
            title: AppText.communityInviteUsername,
            leading: const AppIcon(AppIcons.invite),
            hasSeparator: false,
            onTap: () => _inviteByUsername(),
          ),
        ],
      ),
      WhoIsWhoCard(
        playsStore: widget.playsStore,
        communityId: _id,
        members: details.members,
        myId: myId,
      ),
    ];
  }

  Future<void> _confirmAndRun(
    String title,
    String content,
    Future<void> Function() action,
  ) async {
    if (await confirm(title, content) && mounted) {
      await run(action);
    }
  }

  Future<void> _inviteByUsername() async {
    final username = await askForText(AppText.communityInviteMember, AppText.communityUsername);
    if (username != null && mounted) {
      await run(() => _store.inviteToCommunity(_id, username));
    }
  }

  Future<void> _inviteFriend(CommunityDetails details) async {
    final friend = await Navigator.push<CommunityUser>(
      context,
      MaterialPageRoute<CommunityUser>(
        settings: const RouteSettings(name: SearchSelectionPage.playersPageRoute),
        builder: (_) => SearchSelectionPage<CommunityUser>(
          title: AppText.communityInviteFriend,
          searchHint: AppText.communitySearchMembers,
          items: _store.friends
              .where((friend) =>
                  !details.members.contains(friend) && !details.invited.contains(friend))
              .toList(),
          nameOf: (friend) => friend.name,
          leadingOf: (friend) => CommunityUserAvatar(user: friend),
        ),
      ),
    );
    if (friend != null && mounted) {
      await run(() => _store.inviteToCommunity(_id, friend.username));
    }
  }

  Future<void> _showMember(CommunityUser member, {required bool canManage}) async {
    final playsStore = widget.playsStore;
    final player = playsStore.playerOf(member);
    final action = await _choose(
      member.name,
      picture: CommunityUserAvatar(user: member, size: _menuPictureSize),
      [
        MenuOption(
          value: () => Navigator.push<void>(
            context,
            MaterialPageRoute<void>(
              settings: const RouteSettings(name: MemberStatisticsPage.pageRoute),
              builder: (_) => MemberStatisticsPage(
                playsStore: playsStore,
                user: member,
                communityId: _id,
                hasCollection: member.id != _store.me?.id,
              ),
            ),
          ),
          title: AppText.memberStats,
          icon: AppIcons.statistics,
        ),
        MenuOption(
          value: () =>
              pickPlayerOf(context, playsStore, member, (player) => _link(member, player)),
          title: AppText.memberPickPlayer,
          icon: AppIcons.thatIsMe,
        ),
        if (player != null && member.id != _store.me?.id)
          MenuOption(
            value: () => _link(member, null),
            title: AppText.memberForgetPlayer,
            icon: AppIcons.undo,
          ),
        if (canManage) ...[
          MenuOption(
            value: () => _confirmAndRun(
              AppText.communityGive,
              sprintf(AppText.communityGiveWarningFormat, [member.name]),
              () => _store.giveCommunity(_id, member.id),
            ),
            title: AppText.communityGive,
            icon: AppIcons.crown,
          ),
          MenuOption(
            value: () => _confirmAndRun(
              AppText.communityRemoveMember,
              sprintf(AppText.communityRemoveMemberWarningFormat, [member.name]),
              () => _store.removeMember(_id, member.id),
            ),
            title: AppText.communityRemoveMember,
            icon: AppIcons.remove,
            isDangerous: true,
          ),
        ],
      ],
    );
    if (mounted) {
      await action?.call();
    }
  }

  Future<void> _link(CommunityUser member, Player? player) => run(() async {
        await widget.playsStore.link(member, player);
        await widget.playsStore.load(_id);
      });
}
