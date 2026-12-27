import 'package:board_games_companion/common/enums/playthrough_status.dart';
import 'package:board_games_companion/models/bgg/bgg_play_record.dart';
import 'package:board_games_companion/models/hive/board_game_details.dart';
import 'package:board_games_companion/models/hive/player.dart';
import 'package:board_games_companion/models/hive/playthrough.dart';
import 'package:board_games_companion/models/play_stats_filter.dart';
import 'package:board_games_companion/stores/player_extras_store.dart';
import 'package:board_games_companion/utilities/bgg_import_planner.dart';
import 'package:board_games_companion/utilities/bgg_play_converter.dart';
import 'package:board_games_companion/utilities/player_statistics_calculator.dart';
import 'package:flutter_test/flutter_test.dart';

import '../mocks/temporary_file_service.dart';

void main() {
  const me = Player(id: 'me', name: 'Me', bggName: 'me_bgg');
  const friend = Player(id: 'friend', name: 'Friend', bggName: 'Friend_BGG');
  const meOnBgg = BggRecordPlayer(name: 'M', username: 'ME_bgg');
  const friendOnBgg = BggRecordPlayer(name: 'F', username: 'friend_bgg', isWinner: true);
  const stranger = BggRecordPlayer(name: 'Stranger', score: 5);

  BggPlayRecord record(
    int id, {
    int day = 1,
    String game = '10',
    List<BggRecordPlayer> players = const [meOnBgg, friendOnBgg],
    int quantity = 1,
  }) =>
      BggPlayRecord(
        id: id,
        boardGameId: game,
        boardGameName: 'Game $game',
        date: DateTime(2025, 3, day, 12),
        players: players,
        quantity: quantity,
      );

  Playthrough play(
    String id, {
    int day = 1,
    String game = '10',
    List<String> players = const ['me', 'friend'],
    int? bggPlayId,
  }) =>
      Playthrough(
        id: id,
        boardGameId: game,
        playerIds: players,
        scoreIds: const [],
        startDate: DateTime(2025, 3, day, 22, 30),
        status: PlaythroughStatus.Finished,
        bggPlayId: bggPlayId,
      );

  BggImportPlan plan(
    List<BggPlayRecord> records,
    List<Playthrough> playthroughs, {
    Player owner = friend,
  }) =>
      planBggImport(records: records, owner: owner, me: me, playthroughs: playthroughs);

  group('GIVEN plays from the BGG account of a friend ', () {
    test('WHEN I was at the table THEN the play is new, otherwise it is elsewhere', () {
      final result = plan([
        record(1),
        record(2, players: [friendOnBgg, stranger]),
        record(3, players: []),
      ], []);
      expect(result.newPlays.map((r) => r.id), [1]);
      expect(result.elsewherePlays.map((r) => r.id), [2, 3]);
    });

    test('WHEN I recorded the same evening THEN it is not counted twice', () {
      final result = plan([record(1), record(2)], [play('a')]);
      expect(result.duplicates, 1);
      expect(result.newPlays.length, 1);
    });

    test('WHEN the day or the number of players differs THEN I have to decide', () {
      final result = plan([
        record(1, day: 2),
        record(2, day: 9, players: [meOnBgg, friendOnBgg, stranger]),
        record(3, day: 20),
      ], [
        play('a'),
        play('b', day: 9),
      ]);
      expect(result.possibleDuplicates.map((r) => r.id), [1, 2]);
      expect(result.newPlays.map((r) => r.id), [3]);
    });

    test('WHEN a play was imported before THEN it is skipped', () {
      final result = plan([record(1)], [play('a', bggPlayId: 1)]);
      expect(result.alreadyImported, 1);
      expect(result.newPlays, isEmpty);
    });
  });

  test('GIVEN plays logged on an expansion WHEN importing THEN they match the base game', () {
    BggImportPlan planWithExpansion(List<BggPlayRecord> records, {bool isTicked = true}) =>
        planBggImport(
          records: records,
          owner: friend,
          me: me,
          playthroughs: [play('a')],
          expansionIds: {
            if (isTicked) 'a': ['11'],
          },
          baseGameIdOf: (id) => id == '11' ? '10' : null,
        );

    expect(planWithExpansion([record(1, game: '11')]).duplicates, 1);
    expect(
      planWithExpansion([record(1, game: '11')], isTicked: false).possibleDuplicates,
      hasLength(1),
    );
    // The same evening logged on both games
    final both = planWithExpansion([record(1), record(2, game: '11')], isTicked: false);
    expect(both.duplicates, 1);
    expect(both.possibleDuplicates.map((r) => r.id), [2]);
    expect(both.newPlays, isEmpty);
  });

  test('GIVEN my own account WHEN no players were logged THEN the plays are still mine', () {
    final result = plan([record(1, players: [])], [], owner: me);
    expect(result.newPlays.length, 1);
    expect(result.elsewherePlays, isEmpty);
  });

  test('GIVEN plays in the app WHEN comparing with BGG THEN only the missing ones are left', () {
    final missing = findPlaysMissingOnBgg(
      records: [record(1), record(2, day: 5, quantity: 2)],
      me: me,
      playthroughs: [
        play('a'),
        play('b', day: 5),
        play('c', day: 5),
        play('d', day: 5),
        play('e', day: 9, players: ['friend', 'x']),
        play('f', day: 28, bggPlayId: 2),
      ],
    );
    expect(missing.map((p) => p.id), ['d']);
  });

  group('GIVEN plays without me ', () {
    test('WHEN converting them THEN winners without points still count', () {
      final plays = ConvertedPlays(
        owner: friend,
        records: [
          record(1, players: [friendOnBgg, stranger]),
          record(2, game: '20', quantity: 2, players: [
            friendOnBgg,
            const BggRecordPlayer(name: 'Stranger', isWinner: true),
          ]),
          record(3, game: '30', players: [
            const BggRecordPlayer(name: 'Friend', score: 3),
            const BggRecordPlayer(name: 'Stranger', score: 8),
          ]),
        ],
        knownPlayers: const [me, friend],
        knownBoardGames: const {'10': BoardGameDetails(id: '10', name: 'Known')},
      );
      final statistics = calculatePlayerProfileStatistics(
        playerId: friend.id,
        finishedPlaythroughs: plays.playthroughs,
        scores: plays.scores,
        boardGamesById: plays.boardGamesById,
        playersById: {for (final player in plays.players) player.id: player},
        now: DateTime(2026),
      )!;
      expect(statistics.totalPlays, 4);
      expect([statistics.competitiveRecord.wins, statistics.competitiveRecord.plays], [1, 2]);
      expect([statistics.coopRecord.wins, statistics.coopRecord.plays], [2, 2]);
      expect(isCoopGame(plays.boardGamesById['20']), isTrue);
      expect(statistics.headToHeadRecords.single.opponent.name, 'Stranger');
      expect(statistics.headToHeadRecords.single.sharedPlays, 4);
    });
  });

  test('GIVEN extras WHEN they are saved THEN they are the same after loading', () async {
    final fileService = TemporaryFileService();
    final store = PlayerExtrasStore(fileService);
    await store.setMyPlayerId('me');
    await store.setFirstPlayerId('play', 'friend');
    await store.setExpansionIds('play', ['11']);
    await store.setBaseGameId('11', '10');
    await store.setMovedFrom('play', '11');
    await store.setElsewherePlays('friend', [
      record(4, players: [friendOnBgg, stranger], quantity: 3)
    ]);

    final loadedStore = PlayerExtrasStore(fileService);
    await loadedStore.load();
    expect(loadedStore.myPlayerId, 'me');
    expect(loadedStore.firstPlayerIds, {'play': 'friend'});
    expect(loadedStore.expansionIds, {
      'play': ['11'],
    });
    expect(loadedStore.baseGameIds, {'11': '10'});
    expect(loadedStore.movedFrom, {'play': '11'});
    final loadedPlay = loadedStore.elsewherePlays('friend').single;
    expect(loadedPlay.toJson(), store.elsewherePlays('friend').single.toJson());
    expect(loadedPlay.players.last.score, 5);
  });
}
