import 'package:board_games_companion/models/hive/board_game_details.dart';
import 'package:board_games_companion/models/hive/board_game_expansion.dart';
import 'package:board_games_companion/models/hive/playthrough.dart';
import 'package:board_games_companion/models/hive/score.dart';
import 'package:board_games_companion/services/expansions_service.dart';
import 'package:board_games_companion/stores/player_extras_store.dart';
import 'package:mobx/mobx.dart' show ObservableList, ObservableMap;
import 'package:mocktail/mocktail.dart';

import 'board_games_store_mock.dart';
import 'playthroughs_store_mock.dart';
import 'scores_store_mock.dart';
import 'temporary_file_service.dart';

/// A base game with expansions, one of them with plays of its own. Changes are kept in memory.
class ExpansionsTestData {
  ExpansionsTestData() {
    registerFallbackValue(settlers);
    registerFallbackValue(playthroughs.first);
    registerFallbackValue(scores.first);
    when(() => boardGamesStore.allBoardGames)
        .thenAnswer((_) => ObservableList.of(boardGames.values.toList()));
    when(() => boardGamesStore.allBoardGamesMap).thenAnswer((_) => ObservableMap.of(boardGames));
    when(() => boardGamesStore.addOrUpdateBoardGame(any())).thenAnswer((invocation) async {
      final game = invocation.positionalArguments.single as BoardGameDetails;
      boardGames[game.id] = game;
    });
    when(() => playthroughsStore.playthroughs)
        .thenAnswer((_) => ObservableList.of(playthroughs));
    when(() => playthroughsStore.updatePlaythrough(any())).thenAnswer((invocation) async {
      final play = invocation.positionalArguments.single as Playthrough;
      playthroughs[playthroughs.indexWhere((p) => p.id == play.id)] = play;
      return true;
    });
    when(() => scoresStore.scores).thenAnswer((_) => ObservableList.of(scores));
    when(() => scoresStore.addOrUpdateScore(any())).thenAnswer((invocation) async {
      final score = invocation.positionalArguments.single as Score;
      scores[scores.indexWhere((s) => s.id == score.id)] = score;
      return true;
    });
  }

  static const settlers = BoardGameDetails(
    id: '1',
    name: 'Settlers',
    isOwned: true,
    isExpansion: false,
    expansions: [
      BoardGameExpansion(id: '2', name: 'Settlers: Seafarers'),
      BoardGameExpansion(id: '3', name: 'Settlers: Not owned'),
    ],
  );

  /// The very same link as in the base game, the other way around.
  static const seafarers = BoardGameDetails(
    id: '2',
    name: 'Settlers: Seafarers',
    isOwned: true,
    isExpansion: true,
    expansions: [BoardGameExpansion(id: '1', name: 'Settlers')],
  );
  static const notOwned =
      BoardGameDetails(id: '3', name: 'Settlers: Not owned', isExpansion: true);
  static const unknown =
      BoardGameDetails(id: '4', name: 'Another: Promo', isOwned: true, isExpansion: true);
  static const another =
      BoardGameDetails(id: '5', name: 'Another', isOwned: true, isExpansion: false);

  final boardGamesStore = MockBoardGamesStore();
  final playthroughsStore = MockPlaythroughsStore();
  final scoresStore = MockScoresStore();
  final extrasStore = PlayerExtrasStore(TemporaryFileService());
  final boardGames = {
    for (final game in [settlers, seafarers, notOwned, unknown, another]) game.id: game,
  };
  final playthroughs = [_play('onBase', '1'), _play('onExpansion', '2')];
  final scores = [
    const Score(id: 's', playerId: 'p', boardGameId: '2', playthroughId: 'onExpansion'),
  ];

  late final expansionsService =
      ExpansionsService(boardGamesStore, playthroughsStore, scoresStore, extrasStore);

  static Playthrough _play(String id, String boardGameId) => Playthrough(
        id: id,
        boardGameId: boardGameId,
        playerIds: const ['p'],
        scoreIds: const ['s'],
        startDate: DateTime(2020),
      );
}
