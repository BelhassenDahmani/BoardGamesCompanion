import 'package:animations/animations.dart';
import 'package:basics/basics.dart';
import 'package:board_games_companion/models/hive/playthrough_note.dart';
import 'package:firebase_analytics/observer.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'common/app_language.dart';
import 'common/app_text.dart';
import 'common/app_theme.dart';
import 'injectable.dart';
import 'models/hive/player.dart';
import 'models/navigation/board_game_details_page_arguments.dart';
import 'models/navigation/create_board_game_page_arguments.dart';
import 'models/navigation/edit_playthrough_page_arguments.dart';
import 'models/navigation/play_now_arguments.dart';
import 'models/navigation/player_page_arguments.dart';
import 'models/navigation/player_statistics_page_arguments.dart';
import 'models/navigation/playthough_note_page_arguments.dart';
import 'models/navigation/playthrough_migration_page_arguments.dart';
import 'models/navigation/playthroughs_page_arguments.dart';
import 'models/playthroughs/playthrough_players_selection_result.dart';
import 'models/results/board_game_creation_result.dart';
import 'pages/bg_stats/bg_stats_export_page.dart';
import 'pages/collections/game_owners_row.dart';
import 'pages/about/about_page.dart';
import 'pages/bgg_sync/bgg_export_page.dart';
import 'pages/bgg_sync/bgg_import_page.dart';
import 'pages/board_game_details/board_game_details_page.dart';
import 'pages/board_game_details/board_game_details_view_model.dart';
import 'pages/community/community_details_page.dart';
import 'pages/community/community_page.dart';
import 'pages/community/game_table_form_page.dart';
import 'pages/community/game_table_page.dart';
import 'pages/create_board_game/create_board_game_page.dart';
import 'pages/create_board_game/create_board_game_view_model.dart';
import 'pages/edit_playthrough/edit_playthrough_page.dart';
import 'pages/edit_playthrough/edit_playthrough_view_model.dart';
import 'pages/edit_playthrough/playthrough_note_page.dart';
import 'pages/edit_playthrough/playthrough_note_view_model.dart';
import 'pages/expansions/expansions_page.dart';
import 'pages/finger_picker/finger_picker_page.dart';
import 'pages/game_suggestions/game_suggestions_page.dart';
import 'pages/home/home_page.dart';
import 'pages/home/home_view_model.dart';
import 'pages/player/player_page.dart';
import 'pages/player/player_view_model.dart';
import 'pages/player_statistics/player_games_page.dart';
import 'pages/player_statistics/player_plays_page.dart';
import 'pages/player_statistics/player_statistics_view_model.dart';
import 'pages/player_statistics/players_comparison_page.dart';
import 'pages/player_statistics/players_ranking_page.dart';
import 'pages/player_statistics/players_shared_games_page.dart';
import 'pages/playthroughs/playthrough_migration_page.dart';
import 'pages/playthroughs/playthrough_migration_view_model.dart';
import 'pages/playthroughs/playthrough_players_selection_page.dart';
import 'pages/playthroughs/playthrough_players_selection_view_model.dart';
import 'pages/playthroughs/playthroughs_page.dart';
import 'pages/playthroughs/playthroughs_view_model.dart';
import 'pages/settings/settings_page.dart';
import 'pages/settings/settings_view_model.dart';
import 'pages/shelf_scan/shelf_scan_page.dart';
import 'pages/statistics/statistics_page.dart';
import 'services/bgg_import_service.dart';
import 'services/bgg_sync_service.dart';
import 'services/bgg_token_service.dart';
import 'services/community_notifications.dart';
import 'services/community_watcher.dart';
import 'services/expansions_service.dart';
import 'services/file_service.dart';
import 'services/preferences_service.dart';
import 'services/shelf_comparer.dart';
import 'services/shelf_reader.dart';
import 'stores/board_games_store.dart';
import 'stores/community_media_store.dart';
import 'stores/community_plays_store.dart';
import 'stores/community_store.dart';
import 'stores/community_token_store.dart';
import 'stores/game_owners_store.dart';
import 'stores/player_extras_store.dart';
import 'stores/players_store.dart';
import 'stores/playthroughs_store.dart';
import 'stores/scores_store.dart';
import 'utilities/analytics_route_observer.dart';

class BoardGamesCompanionApp extends StatefulWidget {
  const BoardGamesCompanionApp({
    super.key,
  });

  @override
  BoardGamesCompanionAppState createState() => BoardGamesCompanionAppState();
}

class BoardGamesCompanionAppState extends State<BoardGamesCompanionApp> {
  late FirebaseAnalyticsObserver _analyticsObserver;
  late AnalyticsRouteObserver _analyticsRouteObserver;
  final CommunityWatcher _communityWatcher = getIt<CommunityWatcher>();

  @override
  void initState() {
    super.initState();
    listenToLanguage((_) => _showNewLanguage());
    _analyticsObserver = getIt<FirebaseAnalyticsObserver>();
    _analyticsRouteObserver = getIt<AnalyticsRouteObserver>();
    WidgetsBinding.instance.addPostFrameCallback((_) => _communityWatcher.start());
  }

  /// Every text has to be read again, also the ones in widgets that never change otherwise. The
  /// open pages stay open.
  void _showNewLanguage() {
    void rebuild(Element element) {
      element
        ..markNeedsBuild()
        ..visitChildren(rebuild);
    }

    if (mounted) {
      rebuild(context as Element);
    }
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: AppText.appTitle,
      navigatorKey: _communityWatcher.navigatorKey,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.theme,
      locale: appLanguage.locale,
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      supportedLocales: AppLanguage.values.map((language) => language.locale),
      navigatorObservers: [_analyticsObserver, _analyticsRouteObserver],
      initialRoute: HomePage.pageRoute,
      onGenerateRoute: (RouteSettings routeSettings) {
        switch (routeSettings.name) {
          case HomePage.pageRoute:
            final viewModel = getIt<HomeViewModel>();

            return MaterialPageRoute<dynamic>(
              settings: routeSettings,
              builder: (_) => HomePage(viewModel: viewModel),
            );

          case BoardGamesDetailsPage.pageRoute:
            final arguments = routeSettings.arguments as BoardGameDetailsPageArguments;

            final preferencesService = getIt<PreferencesService>();
            final viewModel = getIt<BoardGameDetailsViewModel>();
            viewModel.setBoardGameId(arguments.boardGameId);
            viewModel.setBoardGameImageHeroId(arguments.boardGameImageHeroId);

            return MaterialPageRoute<dynamic>(
              settings: routeSettings,
              builder: (BuildContext context) => BoardGamesDetailsPage(
                viewModel: viewModel,
                navigatingFromType: arguments.navigatingFromType,
                preferencesService: preferencesService,
                expansionsService: getIt<ExpansionsService>(),
                communityStore: getIt<CommunityStore>(),
                mediaStore: getIt<CommunityMediaStore>(),
                owners: GameOwnersRow(
                  ownersStore: getIt<GameOwnersStore>(),
                  boardGamesStore: getIt<BoardGamesStore>(),
                  boardGameId: arguments.boardGameId,
                ),
              ),
            );

          case PlayerPage.pageRoute:
            final arguments = routeSettings.arguments as PlayerPageArguments;
            final playersViewModel = getIt<PlayerViewModel>();

            playersViewModel.setPlayer(arguments.player);

            return MaterialPageRoute<dynamic>(
              settings: routeSettings,
              builder: (BuildContext context) => PlayerPage(
                viewModel: playersViewModel,
                statisticsViewModel: getIt<PlayerStatisticsViewModel>(),
                extrasStore: getIt<PlayerExtrasStore>(),
                playsStore: getIt<CommunityPlaysStore>(),
              ),
            );

          case PlaythroughsPage.pageRoute:
            final arguments = routeSettings.arguments as PlaythroughsPageArguments;

            final viewModel = getIt<PlaythroughsViewModel>();
            // An expansion is played with its base game. The one that still has plays of its own
            // opens as it is, so that they don't go missing.
            final expansionsService = getIt<ExpansionsService>();
            final openedGame = arguments.boardGameDetails;
            final baseGame = expansionsService.separatePlays(openedGame.id).isEmpty
                ? expansionsService.baseGameOf(openedGame.id)
                : null;
            viewModel.setBoardGame(baseGame ?? openedGame);
            viewModel.setBoardGameImageHeroId(arguments.boardGameImageHeroId);

            return MaterialPageRoute<dynamic>(
              settings: routeSettings,
              builder: (BuildContext context) => PlaythroughsPage(
                viewModel: viewModel,
                initialExpansionIds: {if (baseGame != null) openedGame.id},
              ),
            );

          case PlayNowArguments.route:
            final arguments = routeSettings.arguments as PlayNowArguments;
            final viewModel = getIt<PlaythroughsViewModel>();
            viewModel.setBoardGame(arguments.boardGame);
            viewModel.setBoardGameImageHeroId(arguments.boardGame.id);

            return MaterialPageRoute<dynamic>(
              // Other pages go back to the page of the game by its name
              settings: RouteSettings(
                name: PlaythroughsPage.pageRoute,
                arguments: PlaythroughsPageArguments(
                  boardGameDetails: arguments.boardGame,
                  boardGameImageHeroId: arguments.boardGame.id,
                ),
              ),
              builder: (_) => PlaythroughsPage(
                viewModel: viewModel,
                initialExpansionIds: arguments.expansionIds,
                initialPlayers: arguments.players,
                initialTabIndex: PlaythroughsPage.logGameTabIndex,
              ),
            );

          case GameSuggestionsPage.pageRoute:
            return MaterialPageRoute<dynamic>(
              settings: routeSettings,
              builder: (_) => GameSuggestionsPage(
                boardGamesStore: getIt<BoardGamesStore>(),
                playthroughsStore: getIt<PlaythroughsStore>(),
                playersStore: getIt<PlayersStore>(),
                extrasStore: getIt<PlayerExtrasStore>(),
                expansionsService: getIt<ExpansionsService>(),
              ),
            );

          case StatisticsPage.pageRoute:
            return MaterialPageRoute<dynamic>(
              settings: routeSettings,
              builder: (_) => StatisticsPage(
                viewModel: getIt<PlayerStatisticsViewModel>(),
                communityStore: getIt<CommunityStore>(),
                playsStore: getIt<CommunityPlaysStore>(),
              ),
            );

          case CommunityPage.pageRoute:
            return MaterialPageRoute<dynamic>(
              settings: routeSettings,
              builder: (_) => CommunityPage(
                store: getIt<CommunityStore>(),
                playsStore: getIt<CommunityPlaysStore>(),
                mediaStore: getIt<CommunityMediaStore>(),
                notifications: getIt<CommunityNotifications>(),
              ),
            );

          case CommunityDetailsPage.pageRoute:
            final communityId = routeSettings.arguments as String;

            return MaterialPageRoute<dynamic>(
              settings: routeSettings,
              builder: (_) => CommunityDetailsPage(
                store: getIt<CommunityStore>(),
                playsStore: getIt<CommunityPlaysStore>(),
                mediaStore: getIt<CommunityMediaStore>(),
                playthroughsStore: getIt<PlaythroughsStore>(),
                boardGamesStore: getIt<BoardGamesStore>(),
                communityId: communityId,
              ),
            );

          case GameTableFormPage.pageRoute:
            final arguments = routeSettings.arguments as GameTableFormArguments;

            return MaterialPageRoute<dynamic>(
              settings: routeSettings,
              builder: (_) => GameTableFormPage(
                store: getIt<CommunityStore>(),
                arguments: arguments,
                ownersStore: getIt<GameOwnersStore>(),
              ),
            );

          case GameTablePage.pageRoute:
            final tableId = routeSettings.arguments as String;

            return MaterialPageRoute<dynamic>(
              settings: routeSettings,
              builder: (_) => GameTablePage(
                store: getIt<CommunityStore>(),
                playsStore: getIt<CommunityPlaysStore>(),
                mediaStore: getIt<CommunityMediaStore>(),
                boardGamesStore: getIt<BoardGamesStore>(),
                playersStore: getIt<PlayersStore>(),
                tableId: tableId,
                ownersStore: getIt<GameOwnersStore>(),
              ),
            );

          case EditPlaythroughPage.pageRoute:
            final arguments = routeSettings.arguments as EditPlaythroughPageArguments;
            final viewModel = getIt<EditPlaythoughViewModel>();
            viewModel.setBoardGameId(arguments.boardGameId);
            viewModel.setPlaythroughId(arguments.playthroughId);

            return PageRouteBuilder<dynamic>(
              settings: routeSettings,
              pageBuilder: (_, __, ___) => EditPlaythroughPage(
                viewModel: viewModel,
                goBackPageRoute: arguments.goBackPageRoute,
                communityStore: getIt<CommunityStore>(),
                playsStore: getIt<CommunityPlaysStore>(),
                mediaStore: getIt<CommunityMediaStore>(),
                extrasStore: getIt<PlayerExtrasStore>(),
                expansionsService: getIt<ExpansionsService>(),
              ),
              transitionsBuilder: (_, animation, secondaryAnimation, child) => FadeScaleTransition(
                animation: animation,
                child: child,
              ),
            );

          case PlayerPlaysPage.pageRoute:
            final arguments = routeSettings.arguments as PlayerPlaysPageArguments;
            final viewModel = arguments.source ??
                _statisticsViewModel(arguments.player, arguments.isElsewhere);

            return MaterialPageRoute<dynamic>(
              settings: routeSettings,
              builder: (_) => PlayerPlaysPage(
                viewModel: viewModel,
                player: arguments.player,
                opponent: arguments.opponent,
                initialFilter: arguments.filter,
              ),
            );

          case PlayerGamesPage.pageRoute:
            final arguments = routeSettings.arguments as PlayerGamesPageArguments;
            final viewModel = arguments.source ??
                _statisticsViewModel(arguments.player, arguments.isElsewhere);

            return MaterialPageRoute<dynamic>(
              settings: routeSettings,
              builder: (_) => PlayerGamesPage(
                viewModel: viewModel,
                player: arguments.player,
                opponent: arguments.opponent,
                initialFilter: arguments.filter,
              ),
            );

          case PlayersRankingPage.pageRoute:
            final arguments = routeSettings.arguments as PlayersRankingPageArguments;
            final viewModel = getIt<PlayerStatisticsViewModel>();

            return MaterialPageRoute<dynamic>(
              settings: routeSettings,
              builder: (_) => PlayersRankingPage(
                viewModel: viewModel,
                initialFilter: arguments.filter,
              ),
            );

          case PlayersComparisonPage.pageRoute:
            final arguments = routeSettings.arguments as PlayersComparisonPageArguments;
            final viewModel = getIt<PlayerStatisticsViewModel>();

            return MaterialPageRoute<dynamic>(
              settings: routeSettings,
              builder: (_) => PlayersComparisonPage(
                viewModel: viewModel,
                initialPlayer: arguments.player,
                initialOpponent: arguments.opponent,
                initialFilter: arguments.filter,
              ),
            );

          case PlayersSharedGamesPage.pageRoute:
            final arguments = routeSettings.arguments as PlayersSharedGamesPageArguments;

            return MaterialPageRoute<dynamic>(
              settings: routeSettings,
              builder: (_) => PlayersSharedGamesPage(
                viewModel: getIt<PlayerStatisticsViewModel>(),
                player: arguments.player,
                opponent: arguments.opponent,
                isTogether: arguments.isTogether,
                initialFilter: arguments.filter,
              ),
            );

          case BggImportPage.pageRoute:
            final arguments = routeSettings.arguments as BggImportPageArguments;

            return MaterialPageRoute<dynamic>(
              settings: routeSettings,
              builder: (_) => BggImportPage(
                player: arguments.player,
                syncService: getIt<BggSyncService>(),
                importService: getIt<BggImportService>(),
                expansionsService: getIt<ExpansionsService>(),
                extrasStore: getIt<PlayerExtrasStore>(),
                playersStore: getIt<PlayersStore>(),
                playthroughsStore: getIt<PlaythroughsStore>(),
              ),
            );

          case BggExportPage.pageRoute:
            return MaterialPageRoute<dynamic>(
              settings: routeSettings,
              builder: (_) => BggExportPage(
                syncService: getIt<BggSyncService>(),
                expansionsService: getIt<ExpansionsService>(),
                extrasStore: getIt<PlayerExtrasStore>(),
                playersStore: getIt<PlayersStore>(),
                playthroughsStore: getIt<PlaythroughsStore>(),
                scoresStore: getIt<ScoresStore>(),
                boardGamesStore: getIt<BoardGamesStore>(),
              ),
            );

          case BgStatsExportPage.pageRoute:
            return MaterialPageRoute<dynamic>(
              settings: routeSettings,
              builder: (_) => BgStatsExportPage(
                playersStore: getIt<PlayersStore>(),
                playthroughsStore: getIt<PlaythroughsStore>(),
                scoresStore: getIt<ScoresStore>(),
                boardGamesStore: getIt<BoardGamesStore>(),
                extrasStore: getIt<PlayerExtrasStore>(),
                fileService: getIt<FileService>(),
              ),
            );

          case ExpansionsPage.pageRoute:
            return MaterialPageRoute<dynamic>(
              settings: routeSettings,
              builder: (_) => ExpansionsPage(
                expansionsService: getIt<ExpansionsService>(),
                boardGamesStore: getIt<BoardGamesStore>(),
              ),
            );

          case ShelfScanPage.pageRoute:
            return MaterialPageRoute<dynamic>(
              settings: routeSettings,
              builder: (_) => ShelfScanPage(
                reader: getIt<ShelfReader>(),
                comparer: getIt<ShelfComparer>(),
                ownersStore: getIt<GameOwnersStore>(),
              ),
            );

          case FingerPickerPage.pageRoute:
            return MaterialPageRoute<dynamic>(
              settings: routeSettings,
              builder: (_) => const FingerPickerPage(),
            );

          case AboutPage.pageRoute:
            return MaterialPageRoute<dynamic>(
              settings: routeSettings,
              builder: (BuildContext context) => const AboutPage(),
            );

          case SettingsPage.pageRoute:
            final viewModel = getIt<SettingsViewModel>();

            return MaterialPageRoute<dynamic>(
              settings: routeSettings,
              builder: (BuildContext context) => SettingsPage(
                viewModel: viewModel,
                tokenService: getIt<BggTokenService>(),
                tokenStore: getIt<CommunityTokenStore>(),
                extrasStore: getIt<PlayerExtrasStore>(),
                playersStore: getIt<PlayersStore>(),
              ),
            );

          case PlaythroughNotePage.pageRoute:
            final arguments = routeSettings.arguments as PlaythroughNotePageArguments;
            final viewModel = getIt<PlaythroughNoteViewModel>();
            viewModel.setNote(arguments.note);

            return MaterialPageRoute<PlaythroughNote?>(
              settings: routeSettings,
              builder: (BuildContext context) => PlaythroughNotePage(viewModel: viewModel),
            );

          case CreateBoardGamePage.pageRoute:
            final arguments = routeSettings.arguments as CreateBoardGamePageArguments;
            final viewModel = getIt<CreateBoardGameViewModel>();
            if (arguments.boardGameId.isNotNullOrBlank) {
              viewModel.setBoardGameId(arguments.boardGameId!);
            }
            if (arguments.boardGameName.isNotNullOrBlank) {
              viewModel.setBoardGameName(arguments.boardGameName!);
            }

            return PageRouteBuilder<GameCreationResult>(
              settings: routeSettings,
              pageBuilder: (_, __, ___) => CreateBoardGamePage(viewModel: viewModel),
              transitionsBuilder: (_, animation, secondaryAnimation, child) =>
                  FadeThroughTransition(
                animation: animation,
                secondaryAnimation: secondaryAnimation,
                child: child,
              ),
            );

          case PlahtyroughPlayersSelectionPage.pageRoute:
            final viewModel = getIt<PlaythroughPlayersSelectionViewModel>();
            final selectedPlayers = routeSettings.arguments as List<Player>? ?? const [];

            return MaterialPageRoute<PlaythroughPlayersSelectionResult?>(
              settings: routeSettings,
              builder: (BuildContext context) =>
                  PlahtyroughPlayersSelectionPage(
                viewModel: viewModel,
                selectedPlayers: selectedPlayers,
              ),
            );

          case PlaythroughMigrationPage.pageRoute:
            final arguments = routeSettings.arguments as PlaythroughMigrationArguments;
            final viewModel = getIt<PlaythroughMigrationViewModel>();
            viewModel.setPlaythroughMigration(arguments.playthroughMigration);

            return MaterialPageRoute<dynamic>(
              settings: routeSettings,
              builder: (BuildContext context) => PlaythroughMigrationPage(viewModel: viewModel),
            );

          default:
            return null;
        }
      },
    );
  }

  PlayerStatisticsViewModel _statisticsViewModel(Player player, bool isElsewhere) {
    final viewModel = getIt<PlayerStatisticsViewModel>();
    return isElsewhere ? viewModel.elsewhere(player) : viewModel;
  }
}
