import 'dart:async';

import 'package:board_games_companion/injectable.dart';
import 'package:flutter/material.dart';
import 'package:flutter_mobx/flutter_mobx.dart';
import 'package:flutter_speed_dial/flutter_speed_dial.dart';
import 'package:sprintf/sprintf.dart';

import '../../common/app_colors.dart';
import '../../common/app_icons.dart';
import '../../common/app_text.dart';
import '../../common/dimensions.dart';
import '../../models/hive/board_game_details.dart';
import '../../models/home_community.dart';
import '../../models/navigation/board_game_details_page_arguments.dart';
import '../../models/navigation/create_board_game_page_arguments.dart';
import '../../models/navigation/playthroughs_page_arguments.dart';
import '../../models/results/board_game_creation_result.dart';
import '../../services/bgg_token_service.dart';
import '../../stores/bgg_ranking_store.dart';
import '../../stores/board_games_store.dart';
import '../../stores/community_media_store.dart';
import '../../stores/community_plays_store.dart';
import '../../stores/community_store.dart';
import '../../stores/game_owners_store.dart';
import '../../stores/player_extras_store.dart';
import '../../stores/playthroughs_store.dart';
import '../../utilities/screenshot_generator.dart';
import '../../utilities/start_guide.dart';
import '../../widgets/common/app_icon.dart';
import '../../widgets/common/loading_overlay.dart';
import '../../widgets/common/page_container.dart';
import '../../widgets/search/bgg_search.dart';
import '../../widgets/search/collections_search.dart';
import '../base_page_state.dart';
import '../bgg/bgg_page.dart';
import '../board_game_details/board_game_details_page.dart';
import '../collections/all_crowns.dart';
import '../collections/collections_page.dart';
import '../community/community_details_page.dart';
import '../create_board_game/create_board_game_page.dart';
import '../player_statistics/player_statistics_view_model.dart';
import '../players/players_page.dart';
import '../plays/plays_page.dart';
import '../playthroughs/playthroughs_page.dart';
import '../profile/profile_page.dart';
import '../shelf_scan/shelf_scan_page.dart';
import 'home_page_drawer.dart';
import 'home_tab_bar.dart';
import 'home_view_model.dart';

class HomePage extends StatefulWidget {
  const HomePage({
    required this.viewModel,
    super.key,
  });

  static const String pageRoute = '/home';

  final HomeViewModel viewModel;

  static final GlobalKey<ScaffoldMessengerState> homePageGlobalKey =
      GlobalKey<ScaffoldMessengerState>();

  @override
  HomePageState createState() => HomePageState();
}

class HomePageState extends BasePageState<HomePage> with TickerProviderStateMixin {
  late TabController _tabController;
  late final ScreenshotGenerator _screenshotGenerator;

  static const int _numberOfTabs = 5;
  static const int _initialTabIndex = 0;

  /// Shown in a tab of its own, before the collections.
  String? _communityId;

  int get _collectionsTabIndex => _communityId == null ? 0 : 1;

  @override
  void initState() {
    super.initState();

    _screenshotGenerator = getIt<ScreenshotGenerator>();
    _createTabs();
    homeCommunityId.addListener(_changeTabs);

    widget.viewModel.loadData();
  }

  void _createTabs() {
    _communityId = homeCommunityId.value;
    _tabController = TabController(
      initialIndex: _initialTabIndex,
      length: _numberOfTabs + _collectionsTabIndex,
      vsync: this,
    )..addListener(() {
        // MK Force redraw to update FOB
        setState(() {});
      });
  }

  void _changeTabs() {
    final oldTabController = _tabController;
    setState(() => _createTabs());
    // The tabs still use it until the next frame
    WidgetsBinding.instance.addPostFrameCallback((_) => oldTabController.dispose());
  }

  @override
  void dispose() {
    homeCommunityId.removeListener(_changeTabs);
    _tabController.dispose();
    widget.viewModel.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Stack(
        children: [
          ScaffoldMessenger(
            key: HomePage.homePageGlobalKey,
            child: Scaffold(
              drawer: HomePageDrawer(
                guide: StartGuide(
                  getIt<CommunityStore>(),
                  getIt<BggTokenService>(),
                  getIt<BoardGamesStore>(),
                ),
              ),
              body: SafeArea(
                child: PageContainer(
                  child: TabBarView(
                    key: ValueKey(_communityId),
                    controller: _tabController,
                    children: <Widget>[
                      if (_communityId != null) _HomeCommunity(communityId: _communityId!),
                      CollectionsPage(
                        widget.viewModel.collectionsViewModel,
                        widget.viewModel.boardGamesFiltersStore,
                        widget.viewModel.analyticsService,
                        widget.viewModel.rateAndReviewService,
                        ownersStore: getIt<GameOwnersStore>(),
                        crowns: AllCrowns(
                          store: getIt<CommunityStore>(),
                          playsStore: getIt<CommunityPlaysStore>(),
                        ),
                      ),
                      PlaysPage(viewModel: widget.viewModel.playsViewModel),
                      PlayersPage(viewModel: widget.viewModel.playersViewModel),
                      BggPage(
                        hotViewModel: widget.viewModel.hotBoardGamesViewModel,
                        rankingStore: getIt<BggRankingStore>(),
                        boardGamesStore: getIt<BoardGamesStore>(),
                        playthroughsStore: getIt<PlaythroughsStore>(),
                      ),
                      ProfilePage(
                        store: getIt<CommunityStore>(),
                        playsStore: getIt<CommunityPlaysStore>(),
                        extrasStore: getIt<PlayerExtrasStore>(),
                        statisticsViewModel: getIt<PlayerStatisticsViewModel>(),
                      ),
                    ],
                  ),
                ),
              ),
              bottomNavigationBar: HomeTabBar(
                key: ValueKey(_communityId),
                controller: _tabController,
                hasCommunity: _communityId != null,
                initialIndex: _initialTabIndex,
                onTap: (int tabIndex) {
                  if (tabIndex >= _collectionsTabIndex) {
                    widget.viewModel.trackTabChange(tabIndex - _collectionsTabIndex);
                  }
                },
              ),
              floatingActionButton: _tabController.index == _collectionsTabIndex
                  ? Observer(
                      builder: (_) {
                        return SpeedDial(
                          icon: AppIcons.search,
                          foregroundColor: AppColors.onAccentColor,
                          backgroundColor: AppColors.accentColor,
                          activeBackgroundColor: AppColors.redColor,
                          overlayColor: AppColors.dialogBackgroundColor,
                          activeIcon: AppIcons.close,
                          openCloseDial: widget.viewModel.isSearchDialContextMenuOpen,
                          onPress: () => widget.viewModel.isSearchDialContextMenuOpen.value =
                              !widget.viewModel.isSearchDialContextMenuOpen.value,
                          children: [
                            if (widget.viewModel.anyBoardGamesInCollections)
                              SpeedDialChild(
                                child: const AppIcon(AppIcons.gameShelf),
                                backgroundColor: AppColors.accentColor,
                                foregroundColor: AppColors.onAccentColor,
                                labelStyle: const TextStyle(
                                  color: AppColors.onAccentColor,
                                  fontWeight: FontWeight.bold,
                                ),
                                label: AppText.homePageSearchCollectionsDialOptionText,
                                labelBackgroundColor: AppColors.accentColor,
                                shape: const CircleBorder(),
                                onTap: () => _searchCollections(),
                              ),
                            SpeedDialChild(
                              child: const AppIcon(AppIcons.online),
                              backgroundColor: AppColors.greenColor,
                              foregroundColor: AppColors.onAccentColor,
                              labelStyle: const TextStyle(
                                color: AppColors.onAccentColor,
                                fontWeight: FontWeight.bold,
                              ),
                              label: AppText.homePageSearchOnlineDialOptionText,
                              labelBackgroundColor: AppColors.greenColor,
                              shape: const CircleBorder(),
                              onTap: () => _searchBgg(),
                            ),
                            SpeedDialChild(
                              child: const AppIcon(AppIcons.scan),
                              backgroundColor: AppColors.accentColor,
                              foregroundColor: AppColors.onAccentColor,
                              labelStyle: const TextStyle(
                                color: AppColors.onAccentColor,
                                fontWeight: FontWeight.bold,
                              ),
                              label: AppText.shelfPageTitle,
                              labelBackgroundColor: AppColors.accentColor,
                              shape: const CircleBorder(),
                              onTap: () => Navigator.pushNamed(context, ShelfScanPage.pageRoute),
                            ),
                          ],
                        );
                      },
                    )
                  : null,
            ),
          ),
          Observer(
            builder: (_) {
              return _screenshotGenerator.visualState.maybeWhen(
                downloadingImages: (progressPercentage) => LoadingOverlay(
                  title: sprintf(
                    AppText.homePageCollectionScreenshotGenerationProgressFormat,
                    [progressPercentage],
                  ),
                  child: const SizedBox.shrink(),
                ),
                generatingScreenshot: () => const LoadingOverlay(
                  title: AppText.homePageCollectionScreenshotGenerationTitle,
                  child: SizedBox.shrink(),
                ),
                orElse: () => const SizedBox.shrink(),
              );
            },
          ),
        ],
      );

  Future<void> _searchBgg() async {
    final navigatorState = Navigator.of(context);
    await widget.viewModel.rateAndReviewService.increaseNumberOfSignificantActions();
    if (!navigatorState.mounted) {
      return;
    }

    final boardGameResult = await showSearch(
      context: navigatorState.context,
      delegate: BggSearch(
        searchHistory: widget.viewModel.searchHistory,
        sortByOptions: widget.viewModel.searchSortByOptions,
        searchResultsStream: widget.viewModel.searchResultsStream,
        onResultAction: (boardGame, actionType) async =>
            _handleBggSearchResultAction(boardGame, actionType),
        onSortyByUpdate: (sortBy) => widget.viewModel.updateBggSearchSortByOption(sortBy),
        onQueryChanged: (query) => widget.viewModel.updateBggSearchQuery(query),
      ),
    );

    boardGameResult?.when(
      createGame: (boardGameName) => _navigateToCreateNewGame(
        navigatorState,
        boardGameName,
      ),
    );
  }

  Future<void> _searchCollections() async {
    final navigatorState = Navigator.of(context);
    await widget.viewModel.rateAndReviewService.increaseNumberOfSignificantActions();
    if (!navigatorState.mounted) {
      return;
    }

    await showSearch(
      context: navigatorState.context,
      delegate: CollectionsSearch(
        allBoardGames: widget.viewModel.allBoardGames,
        searchHistory: widget.viewModel.searchHistory,
        onResultAction: (boardGame, actionType) async =>
            _handleSearchCollectionsResultAction(boardGame, actionType),
        onSearch: (query) => widget.viewModel.searchCollections(query),
      ),
    );
  }

  Future<void> _handleSearchCollectionsResultAction(
    BoardGameDetails boardGameDetails,
    BoardGameResultActionType actionType,
  ) async {
    switch (actionType) {
      case BoardGameResultActionType.details:
        unawaited(Navigator.pushNamed(
          context,
          BoardGamesDetailsPage.pageRoute,
          arguments: BoardGameDetailsPageArguments(
            boardGameId: boardGameDetails.id,
            boardGameImageHeroId: boardGameDetails.id,
            navigatingFromType: CollectionsPage,
          ),
        ));
        break;
      case BoardGameResultActionType.playthroughs:
        unawaited(Navigator.pushNamed(
          context,
          PlaythroughsPage.pageRoute,
          arguments: PlaythroughsPageArguments(
            boardGameDetails: boardGameDetails,
            boardGameImageHeroId: boardGameDetails.id,
          ),
        ));
        break;
    }
  }

  Future<void> _handleBggSearchResultAction(
    BoardGameDetails boardGameDetails,
    BoardGameResultActionType actionType,
  ) async {
    switch (actionType) {
      case BoardGameResultActionType.details:
        unawaited(Navigator.pushNamed(
          context,
          BoardGamesDetailsPage.pageRoute,
          arguments: BoardGameDetailsPageArguments(
            boardGameId: boardGameDetails.id,
            boardGameImageHeroId: boardGameDetails.id,
            navigatingFromType: CollectionsPage,
          ),
        ));
        break;
      case BoardGameResultActionType.playthroughs:
        break;
    }
  }

  Future<void> _navigateToCreateNewGame(
    NavigatorState navigatorState,
    String boardGameNameNotFound,
  ) async {
    final gameCreationResult = await navigatorState.pushNamed<GameCreationResult>(
      CreateBoardGamePage.pageRoute,
      arguments: CreateBoardGamePageArguments(boardGameName: boardGameNameNotFound),
    );

    gameCreationResult?.maybeWhen(
      saveSuccess: (boardGameId, boardGameName) => _showGameCreatedSnackbar(
        navigatorState,
        boardGameId,
        boardGameName,
      ),
      orElse: () {},
    );
  }

  Future<void> _showGameCreatedSnackbar(
    NavigatorState navigatorState,
    String boardGameId,
    String boardGameName,
  ) async {
    HomePage.homePageGlobalKey.currentState?.showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        margin: Dimensions.snackbarMargin,
        content: Text(sprintf(AppText.createNewGameSuccessFormat, [boardGameName])),
        duration: const Duration(seconds: 10),
        action: SnackBarAction(
          label: AppText.createNewGameSuccessDetailsActionText,
          onPressed: () => navigatorState.pushNamed(
            BoardGamesDetailsPage.pageRoute,
            arguments: BoardGameDetailsPageArguments(
              boardGameId: boardGameId,
              navigatingFromType: CollectionsPage,
              boardGameImageHeroId: boardGameId,
            ),
          ),
        ),
      ),
    );
  }
}

/// Stays as it is while the user looks at the other tabs.
class _HomeCommunity extends StatefulWidget {
  const _HomeCommunity({required this.communityId});

  final String communityId;

  @override
  State<_HomeCommunity> createState() => _HomeCommunityState();
}

class _HomeCommunityState extends State<_HomeCommunity> with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return CommunityDetailsPage(
      store: getIt<CommunityStore>(),
      playsStore: getIt<CommunityPlaysStore>(),
      mediaStore: getIt<CommunityMediaStore>(),
      communityId: widget.communityId,
      isHome: true,
    );
  }
}
