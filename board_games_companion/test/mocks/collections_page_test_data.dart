import 'package:board_games_companion/injectable.dart';
import 'package:board_games_companion/models/sort_by.dart';
import 'package:board_games_companion/pages/collections/collections_page.dart';
import 'package:board_games_companion/pages/collections/collections_view_model.dart';
import 'package:board_games_companion/stores/user_store.dart';
import 'package:board_games_companion/utilities/screenshot_generator.dart';
import 'package:flutter/widgets.dart';
import 'package:mobx/mobx.dart' show ObservableFuture, ObservableList;
import 'package:mocktail/mocktail.dart';
import 'package:screenshot/screenshot.dart';

import 'analytics_service_mock.dart';
import 'board_games_filters_store_mock.dart';
import 'expansions_test_data.dart';
import 'package:board_games_companion/models/community/community_models.dart';
import 'package:board_games_companion/models/hive/player.dart';
import 'package:board_games_companion/stores/community_store.dart';
import 'package:board_games_companion/stores/game_owners_store.dart';
import 'players_store_mock.dart';
import 'rate_and_review_service_mock.dart';

class _MockUserStore extends Mock implements UserStore {}

class _MockCommunityStore extends Mock implements CommunityStore {}

/// The list of games, with the ones of [data].
CollectionsPage createCollectionsPage(
  ExpansionsTestData data, {
  List<Player> players = const [],
  Widget crowns = const SizedBox(),
}) {
  final analyticsService = MockAnalyticsService();
  final rateAndReviewService = MockRateAndReviewService();
  if (getIt.isRegistered<ScreenshotGenerator>()) {
    getIt.unregister<ScreenshotGenerator>();
  }
  getIt.registerSingleton<ScreenshotGenerator>(ScreenshotGenerator(
    screenshotController: ScreenshotController(),
    rateAndReviewService: rateAndReviewService,
    analyticsService: analyticsService,
  ));

  final userStore = _MockUserStore();
  when(() => userStore.loadUser()).thenAnswer((_) => ObservableFuture<void>.value(null));
  final filtersStore = MockBoardGamesFiltersStore();
  when(() => filtersStore.sortByOptions).thenReturn(ObservableList<SortBy>());
  when(() => filtersStore.anyFiltersApplied).thenReturn(false);
  when(() => filtersStore.loadFilterPreferences()).thenAnswer((_) async {});
  final playersStore = MockPlayersStore();
  when(() => playersStore.loadPlayers()).thenAnswer((_) async {});
  when(() => playersStore.activePlayers).thenReturn(players);
  when(() => playersStore.playersById)
      .thenReturn({for (final player in players) player.id: player});
  final communityStore = _MockCommunityStore();
  when(() => communityStore.isSignedIn).thenReturn(false);
  when(() => communityStore.communities).thenReturn(ObservableList<Community>());
  when(() => communityStore.friends).thenReturn(const []);
  when(() => data.boardGamesStore.loadBoardGames()).thenAnswer((_) async {});
  when(() => data.boardGamesStore.allBoardGamesInCollections).thenAnswer(
    (_) => data.boardGames.values.where((game) => game.isInAnyCollection).toList(),
  );
  when(() => data.playthroughsStore.loadPlaythroughs()).thenAnswer((_) async {});
  when(() => data.playthroughsStore.finishedPlaythroughs).thenReturn(data.playthroughs);
  when(() => data.scoresStore.loadScores()).thenAnswer((_) async {});

  return CollectionsPage(
    CollectionsViewModel(
      userStore,
      data.boardGamesStore,
      filtersStore,
      data.scoresStore,
      data.playthroughsStore,
      playersStore,
      data.extrasStore,
    ),
    filtersStore,
    analyticsService,
    rateAndReviewService,
    ownersStore: GameOwnersStore(data.extrasStore, playersStore, communityStore),
    crowns: crowns,
  );
}
