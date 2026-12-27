import 'package:board_games_companion/common/enums/game_classification.dart';
import 'package:board_games_companion/common/enums/game_family.dart';
import 'package:board_games_companion/common/enums/playthrough_status.dart';
import 'package:board_games_companion/injectable.dart';
import 'package:board_games_companion/models/hive/board_game_details.dart';
import 'package:board_games_companion/models/hive/board_game_settings.dart';
import 'package:board_games_companion/models/hive/no_score_game_result.dart';
import 'package:board_games_companion/models/hive/player.dart';
import 'package:board_games_companion/models/hive/playthrough.dart';
import 'package:board_games_companion/models/hive/score.dart';
import 'package:board_games_companion/models/hive/score_game_results.dart';
import 'package:board_games_companion/pages/player_statistics/player_statistics_view_model.dart';
import 'package:board_games_companion/pages/plays/plays_view_model.dart';
import 'package:board_games_companion/services/expansions_service.dart';
import 'package:board_games_companion/services/rate_and_review_service.dart';
import 'package:board_games_companion/stores/player_extras_store.dart';
import 'package:mobx/mobx.dart' show ObservableList, ObservableMap;
import 'package:mocktail/mocktail.dart';

import 'analytics_service_mock.dart';
import 'board_games_store_mock.dart';
import 'players_store_mock.dart';
import 'playthroughs_store_mock.dart';
import 'rate_and_review_service_mock.dart';
import 'scores_store_mock.dart';
import 'temporary_file_service.dart';

/// Stores filled with made up players, games and plays.
class PlayerStatisticsTestData {
  PlayerStatisticsTestData() {
    for (var i = 0; i < 24; i++) {
      final isCoop = i % 6 == 5;
      _addPlay(
        isCoop ? coop.id : (i.isEven ? highest.id : lowest.id),
        i % 4 == 0 ? [alex, blake] : [alex, blake, casey],
        daysAgo: i * 17,
        isCoop: isCoop,
        seed: i,
      );
    }

    // Looked up by every page that extends BasePageState
    final rateAndReviewService = MockRateAndReviewService();
    when(() => rateAndReviewService.shouldRequestReview).thenReturn(false);
    if (getIt.isRegistered<RateAndReviewService>()) {
      getIt.unregister<RateAndReviewService>();
    }
    getIt.registerSingleton<RateAndReviewService>(rateAndReviewService);

    when(() => playersStore.players).thenReturn(ObservableList.of(players));
    when(() => playersStore.activePlayers).thenReturn(players);
    when(() => playersStore.deletedPlayers).thenReturn([]);
    when(() => playersStore.loadPlayers()).thenAnswer((_) async {});
    when(() => playersStore.playersById).thenReturn({for (final p in players) p.id: p});
    when(() => playthroughsStore.finishedPlaythroughs).thenReturn(playthroughs);
    when(() => playthroughsStore.playthroughs).thenReturn(ObservableList.of(playthroughs));
    when(() => playthroughsStore.loadPlaythroughs()).thenAnswer((_) async {});
    when(() => scoresStore.loadScores()).thenAnswer((_) async {});
    when(() => scoresStore.scores).thenReturn(ObservableList.of(scores));
    when(() => boardGamesStore.allBoardGames).thenReturn(ObservableList.of(boardGames));
    when(() => boardGamesStore.allBoardGamesMap)
        .thenReturn(ObservableMap.of({for (final g in boardGames) g.id: g}));
  }

  static const alex = Player(id: 'alex', name: 'Alex', bggName: 'alex_bgg');
  static const blake = Player(id: 'blake', name: 'Blake Longfellow-Montgomery', bggName: 'blake_bgg');
  static const casey = Player(id: 'casey', name: 'Casey');
  static const players = [alex, blake, casey];

  static const highest = BoardGameDetails(
    id: 'highest',
    name: 'The Very Long Name of a Board Game (Second Edition)',
  );
  static const lowest = BoardGameDetails(
    id: 'lowest',
    name: 'Fewest Points',
    settings: BoardGameSettings(gameFamily: GameFamily.LowestScore),
  );
  static const coop = BoardGameDetails(
    id: 'coop',
    name: 'Together',
    settings: BoardGameSettings(
      gameFamily: GameFamily.Cooperative,
      gameClassification: GameClassification.NoScore,
    ),
  );
  static const boardGames = [highest, lowest, coop];

  final playersStore = MockPlayersStore();
  final playthroughsStore = MockPlaythroughsStore();
  final scoresStore = MockScoresStore();
  final boardGamesStore = MockBoardGamesStore();
  final extrasStore = PlayerExtrasStore(TemporaryFileService());
  late final expansionsService =
      ExpansionsService(boardGamesStore, playthroughsStore, scoresStore, extrasStore);
  void ownAllGames({String? photo}) {
    final ownedGames = [
      highest.copyWith(isOwned: true, minPlayers: 2, maxPlayers: 4, avgWeight: 3.4),
      lowest.copyWith(isOwned: true, minPlayers: 2, maxPlayers: 5),
      coop.copyWith(isOwned: true, minPlayers: 1, maxPlayers: 4),
      BoardGameDetails(
        id: 'unplayed',
        name: 'Unplayed',
        isOwned: true,
        minPlayers: 2,
        maxPlayers: 6,
        maxPlaytime: 45,
        thumbnailUrl: photo,
      ),
    ];
    when(() => boardGamesStore.allBoardGames).thenReturn(ObservableList.of(ownedGames));
    when(() => boardGamesStore.allBoardGamesMap)
        .thenReturn(ObservableMap.of({for (final game in ownedGames) game.id: game}));
  }

  /// The view model of the Plays tab. Its widgets look up the expansions on their own.
  PlaysViewModel playsViewModel() {
    if (getIt.isRegistered<ExpansionsService>()) {
      getIt.unregister<ExpansionsService>();
    }
    getIt.registerSingleton<ExpansionsService>(expansionsService);
    return PlaysViewModel(
      playthroughsStore,
      boardGamesStore,
      playersStore,
      scoresStore,
      MockAnalyticsService(),
    );
  }

  final playthroughs = <Playthrough>[];
  final scores = <Score>[];

  late final viewModel =
      PlayerStatisticsViewModel(
    playersStore,
    playthroughsStore,
    scoresStore,
    boardGamesStore,
    extrasStore,
  );

  void _addPlay(
    String boardGameId,
    List<Player> players, {
    required int daysAgo,
    required bool isCoop,
    required int seed,
  }) {
    final id = 'play$seed';
    final start = DateTime.now().subtract(Duration(days: daysAgo, hours: 1));
    playthroughs.add(Playthrough(
      id: id,
      boardGameId: boardGameId,
      playerIds: players.map((p) => p.id).toList(),
      scoreIds: const [],
      startDate: start,
      endDate: start.add(Duration(minutes: 60 + seed)),
      status: PlaythroughStatus.Finished,
    ));
    for (var i = 0; i < players.length; i++) {
      scores.add(Score(
        id: '$id-$i',
        playerId: players[i].id,
        boardGameId: boardGameId,
        playthroughId: id,
        scoreGameResult: isCoop ? null : ScoreGameResult(points: 40.0 + (seed * 7 + i * 11) % 23),
        noScoreGameResult: isCoop
            ? NoScoreGameResult(
                cooperativeGameResult:
                    seed == 5 ? CooperativeGameResult.loss : CooperativeGameResult.win,
              )
            : null,
      ));
    }
  }
}
