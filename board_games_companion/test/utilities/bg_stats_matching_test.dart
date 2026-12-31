import 'dart:convert';

import 'package:board_games_companion/models/hive/board_game_details.dart';
import 'package:board_games_companion/models/hive/player.dart';
import 'package:board_games_companion/models/hive/playthrough.dart';
import 'package:board_games_companion/models/hive/score.dart';
import 'package:board_games_companion/models/hive/score_game_results.dart';
import 'package:board_games_companion/utilities/bg_stats_exporter.dart';
import 'package:board_games_companion/utilities/bg_stats_matching.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const players = {
    'e': Player(id: 'e', name: 'elucide'),
    'a': Player(id: 'a', name: 'Arhad'),
    'k': Player(id: 'k', name: 'khaled'),
    'n': Player(id: 'n', name: 'Nyx'),
  };
  const games = {
    '22827': BoardGameDetails(id: '22827', name: 'StarCraft'),
    '9209': BoardGameDetails(id: '9209', name: 'Azul'),
  };

  final playthroughs = <Playthrough>[];
  final scores = <Score>[];

  void play(String id, String gameId, DateTime date, Map<String, double> points) {
    playthroughs.add(Playthrough(
      id: id,
      boardGameId: gameId,
      playerIds: points.keys.toList(),
      scoreIds: const [],
      startDate: date,
      endDate: date.add(const Duration(hours: 1)),
    ));
    points.forEach((playerId, value) => scores.add(Score(
          id: '$id$playerId',
          playerId: playerId,
          boardGameId: gameId,
          playthroughId: id,
          scoreGameResult: ScoreGameResult(points: value),
        )));
  }

  setUp(() {
    playthroughs.clear();
    scores.clear();
    play('p1', '22827', DateTime(2026, 10, 29, 20), {'e': 20, 'a': 12, 'k': 9});
    play('p2', '22827', DateTime(2026, 10, 29, 23), {'e': 5, 'a': 15});
    play('p3', '9209', DateTime(2026, 11, 2, 21), {'n': 50, 'a': 60});
  });

  /// StarCraft on the same evening, by the names that are used in the other app.
  Map<String, dynamic> backup() => {
        'userInfo': {'meRefId': 7},
        'tags': [
          {'id': 1, 'name': 'x'},
        ],
        'players': [
          {
            'id': 7,
            'uuid': 'BEDIS',
            'name': 'Bedis',
            'modificationDate': '2024-01-01 10:00:00',
            'tags': [
              {'tagRefId': 1},
            ],
          },
          {'id': 8, 'uuid': 'BELHASSAN', 'name': 'Belhassan'},
          {'id': 9, 'uuid': 'KHALED', 'name': 'Khaled '},
        ],
        'games': [
          {'id': 3, 'uuid': 'STARCRAFT', 'name': 'StarCraft: The Board Game', 'bggId': 22827},
        ],
        'locations': <dynamic>[],
        'plays': [
          {
            'uuid': 'PLAY',
            'gameRefId': 3,
            'playDate': '2026-10-29 21:30:00',
            'playerScores': [
              {'playerRefId': 7, 'score': '20'},
              {'playerRefId': 8, 'score': '12'},
              {'playerRefId': 9, 'score': '9'},
            ],
          },
        ],
      };

  BgStatsMatching match(Map<String, dynamic> json, {Map<String, String?> picked = const {}}) =>
      BgStatsMatching(
        backup: BgStatsBackup.parse(jsonEncode(json)),
        playersById: players,
        boardGamesById: games,
        playthroughs: playthroughs,
        scores: scores,
        myPlayerId: 'e',
        pickedPlayers: picked,
      );

  Map<String, dynamic> export(BgStatsMatching matching) => BgStatsExporter(
        playersById: players,
        boardGamesById: games,
        scores: scores,
        everyPlaythrough: playthroughs,
        myPlayerId: 'e',
        knownPlayers: matching.players,
        knownGames: matching.games,
      ).export(
        playthroughs.where((play) => !matching.isLeftOut(play.id)),
        DateTime(2026, 12, 31),
      );

  test('GIVEN a play in both apps WHEN matching THEN it is left out and everybody is known', () {
    final matching = match(backup());
    expect(matching.existingPlays.keys, ['p1']);
    expect(matching.games['22827']!.uuid, 'STARCRAFT');
    expect(
      matching.players.map((id, entry) => MapEntry(id, entry.uuid)),
      {'e': 'BEDIS', 'a': 'BELHASSAN', 'k': 'KHALED'},
    );
    // Me and the same name are certain, the same points aren't
    expect(matching.guessedPlayers, {'a'});

    final json = export(matching);
    final exportedPlayers = json['players'] as List<Map<String, dynamic>>;
    expect(json['plays'], hasLength(2));
    expect(
      exportedPlayers.map((player) => player['uuid']).toSet(),
      {'BEDIS', 'BELHASSAN', BgStatsExporter.uuidOf('player', 'n')},
    );
    final bedis = exportedPlayers.firstWhere((player) => player['uuid'] == 'BEDIS');
    expect(bedis['name'], 'Bedis');
    expect(bedis['modificationDate'], '2024-01-01 10:00:00');
    expect(bedis.containsKey('tags'), isFalse);
    expect((json['userInfo'] as Map<String, dynamic>)['meRefId'], bedis['id']);
    expect(
      (json['games'] as List<Map<String, dynamic>>).map((game) => game['uuid']).toSet(),
      {'STARCRAFT', BgStatsExporter.uuidOf('game', '9209')},
    );
  });

  test('GIVEN the copies of an earlier import WHEN matching THEN the originals are found', () {
    final json = backup();
    (json['players']! as List).insert(
      0,
      {'id': 1, 'uuid': BgStatsExporter.uuidOf('player', 'a'), 'name': 'Arhad'},
    );
    (json['games']! as List).insert(0, {
      'id': 1,
      'uuid': BgStatsExporter.uuidOf('game', '22827'),
      'name': 'StarCraft',
      'bggId': 22827,
    });
    (json['plays']! as List).insert(0, {
      'uuid': BgStatsExporter.uuidOf('play', 'p1'),
      'gameRefId': 1,
      'playDate': '2026-10-29 20:00:00',
      'playerScores': <dynamic>[],
    });
    final matching = match(json);
    expect(matching.players['a']!.uuid, 'BELHASSAN');
    expect(matching.games['22827']!.uuid, 'STARCRAFT');
    expect(matching.existingPlays['p1']!.uuid, 'PLAY');
  });

  test('GIVEN a choice of the user WHEN matching THEN it comes first', () {
    final matching = match(backup(), picked: {'a': null, 'n': 'BELHASSAN'});
    expect(matching.players.containsKey('a'), isFalse);
    expect(matching.players['n']!.uuid, 'BELHASSAN');
    expect(matching.guessedPlayers, isEmpty);
    // Arhad has played with Nyx, so they can't be the same person
    expect(
      matching.playersToPickFor('a').map((entry) => entry.uuid),
      isNot(contains('BELHASSAN')),
    );

    matching.toggleSentAnyway('p1');
    expect(export(matching)['plays'], hasLength(3));
  });

  test('GIVEN another day WHEN matching THEN only the same points make it the same play', () {
    final json = backup();
    ((json['plays']! as List).first as Map)['playDate'] = '2026-10-30 00:40:00';
    expect(match(json).existingPlays.keys, ['p1']);
    ((json['plays']! as List).first as Map)['playDate'] = '2026-10-31 00:40:00';
    expect(match(json).existingPlays, isEmpty);
  });

  test('GIVEN another file WHEN reading it THEN it is refused', () {
    expect(() => BgStatsBackup.parse('[1]'), throwsFormatException);
    expect(() => BgStatsBackup.parse('PK..'), throwsFormatException);
  });
}
