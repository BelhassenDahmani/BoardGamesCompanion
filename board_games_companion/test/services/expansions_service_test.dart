import 'package:board_games_companion/common/enums/game_family.dart';
import 'package:board_games_companion/models/hive/board_game_details.dart';
import 'package:board_games_companion/models/hive/board_game_settings.dart';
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

  test('GIVEN another way of scoring WHEN moving plays THEN they stay where they are', () async {
    data.boardGames['1'] = ExpansionsTestData.settlers
        .copyWith(settings: const BoardGameSettings(gameFamily: GameFamily.Cooperative));
    expect(await service.mergeIntoBaseGame('2'), 0);
    expect(gameOf('onExpansion'), '2');
  });
}
