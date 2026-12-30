import 'package:board_games_companion/common/enums/game_family.dart';
import 'package:board_games_companion/models/bgg/bgg_play_record.dart';
import 'package:board_games_companion/models/hive/board_game_details.dart';
import 'package:board_games_companion/models/hive/board_game_settings.dart';
import 'package:board_games_companion/models/hive/score.dart';
import 'package:board_games_companion/services/expansions_service.dart';
import 'package:flutter_test/flutter_test.dart';

import '../mocks/expansions_test_data.dart';

void main() {
  late ExpansionsTestData data;
  late ExpansionsService service;

  setUp(() {
    data = ExpansionsTestData();
    service = data.expansionsService;
  });

  String gameOf(String playthroughId) =>
      data.playthroughs.firstWhere((play) => play.id == playthroughId).boardGameId;

  test('GIVEN links from BGG WHEN looking for a base game THEN only expansions have one', () {
    expect(service.baseGameOf('2')?.id, '1');
    expect(service.baseGameOf('3')?.id, '1');
    expect(service.baseGameOf('1'), isNull);
    expect(service.baseGameOf('4'), isNull);
    expect(service.isMissingBaseGame(ExpansionsTestData.unknown), isTrue);
  });

  test('GIVEN an expansion not marked as one WHEN linking THEN the base game stays the base game',
      () {
    data.boardGames['1'] = const BoardGameDetails(id: '1', name: 'Settlers', isOwned: true);
    data.boardGames['2'] = ExpansionsTestData.seafarers.copyWith(isExpansion: null);
    expect(service.baseGameOf('1'), isNull);
    expect(service.expansionsOf('2'), isEmpty);
  });

  test('GIVEN a base game WHEN listing expansions THEN the ones in collections go first', () {
    expect(service.expansionsOf('1').map((expansion) => expansion.id), ['2', '3']);
    expect(service.expansionsOf('2'), isEmpty);
  });

  test('GIVEN an unknown base game WHEN the user picks one THEN they are linked', () async {
    expect(service.possibleBaseGames(ExpansionsTestData.unknown).first.id, '5');
    await service.linkToBaseGame('4', '5');
    expect(service.baseGameOf('4')?.id, '5');
    expect(service.expansionsOf('5').map((expansion) => expansion.id), ['4']);
  });

  test('GIVEN a linked expansion WHEN kept separate THEN it is a game on its own', () async {
    await service.keepSeparate('2');
    expect(service.baseGameOf('2'), isNull);
    expect(service.isMissingBaseGame(ExpansionsTestData.seafarers), isFalse);
    expect(service.expansionsOf('1').map((expansion) => expansion.id), ['3']);
  });

  test('GIVEN plays of an expansion WHEN moved and undone THEN nothing is lost', () async {
    expect(await service.mergeIntoBaseGame('2'), 1);
    expect(gameOf('onExpansion'), '1');
    expect(data.scores.single.boardGameId, '1');
    expect(service.expansionNames('onExpansion'), ['Settlers: Seafarers']);
    expect(service.expansionNames('onBase'), isEmpty);
    expect(data.playthroughs, hasLength(2));

    expect(await service.undoMerge(), 1);
    expect(gameOf('onExpansion'), '2');
    expect(gameOf('onBase'), '1');
    expect(data.scores.single.boardGameId, '2');
    expect(service.expansionNames('onExpansion'), isEmpty);
    expect(service.canUndoMerge, isFalse);
  });

  test('GIVEN another edition WHEN moving the whole game THEN everything follows', () async {
    const settings = BoardGameSettings(gameFamily: GameFamily.LowestScore);
    data.boardGames['1'] = ExpansionsTestData.settlers.copyWith(settings: settings);
    data.boardGames['5'] = ExpansionsTestData.another.copyWith(isOwned: false, isOnWishlist: true);
    data.scores.add(
      const Score(id: 't', playerId: 'p', boardGameId: '1', playthroughId: 'onBase'),
    );
    await data.extrasStore.setGameOwners({'1': ['p']});
    expect(await service.moveGame('1', '5', isWholeGame: true), isTrue);

    expect(gameOf('onBase'), '5');
    expect(gameOf('onExpansion'), '2');
    expect(data.scores.last.boardGameId, '5');
    expect(data.playthroughs, hasLength(2));
    expect(data.boardGames['1']!.isInAnyCollection, isFalse);
    expect(data.boardGames['5']!.isOwned, isTrue);
    expect(data.boardGames['5']!.isOnWishlist, isFalse);
    expect(data.boardGames['5']!.settings, settings);
    // Only the expansions that the user has
    expect(service.baseGameOf('2')?.id, '5');
    expect(service.baseGameOf('3')?.id, '1');
    expect(data.extrasStore.gameOwners, {'5': ['p']});

    // BGG still has them on the old edition
    final record = BggPlayRecord(
      id: 1,
      boardGameId: '1',
      boardGameName: 'Settlers',
      date: DateTime(2020),
      players: const [],
    );
    final replaced =
        data.extrasStore.withReplacedGames([record], service.boardGamesById).single;
    expect(replaced.boardGameId, '5');
    expect(replaced.boardGameName, 'Another');

    // And back again
    expect(await service.moveGame('5', '1', isWholeGame: true), isTrue);
    expect(gameOf('onBase'), '1');
    expect(data.extrasStore.replacedGames, {'5': '1'});
  });

  test('GIVEN another edition WHEN moving only the plays THEN both stay in the collections',
      () async {
    expect(await service.moveGame('1', '5', isWholeGame: false), isTrue);
    expect(gameOf('onBase'), '5');
    expect(data.boardGames['1']!.isOwned, isTrue);
    expect(data.extrasStore.replacedGames, isEmpty);
    expect(service.baseGameOf('2')?.id, '1');
    expect(await service.moveGame('1', '1', isWholeGame: false), isFalse);
  });

  test('GIVEN another way of scoring WHEN moving plays THEN they stay where they are', () async {
    data.boardGames['1'] = ExpansionsTestData.settlers
        .copyWith(settings: const BoardGameSettings(gameFamily: GameFamily.Cooperative));
    expect(await service.mergeIntoBaseGame('2'), 0);
    expect(gameOf('onExpansion'), '2');
  });
}
