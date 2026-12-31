import 'dart:convert';

import 'package:board_games_companion/models/hive/playthrough_note.dart';
import 'package:board_games_companion/models/hive/score_game_results.dart';
import 'package:board_games_companion/utilities/bg_stats_exporter.dart';
import 'package:flutter_test/flutter_test.dart';

import '../mocks/player_statistics_test_data.dart';

void main() {
  final data = PlayerStatisticsTestData();
  final now = DateTime(2026, 12, 31, 19, 5, 9);

  BgStatsExporter exporter({List<dynamic>? scores}) => BgStatsExporter(
        playersById: data.playersStore.playersById,
        boardGamesById: {
          ...data.boardGamesStore.allBoardGamesMap,
          '36218': PlayerStatisticsTestData.highest.copyWith(id: '36218', name: 'Dominion'),
        },
        scores: scores?.cast() ?? data.scores,
        everyPlaythrough: data.playthroughs,
        firstPlayerIds: const {'play0': 'blake'},
        expansionIds: const {
          'play0': ['36218', 'gone'],
        },
        myPlayerId: 'alex',
      );

  Map<String, dynamic> export(BgStatsExporter exporter) =>
      jsonDecode(jsonEncode(exporter.export(data.playthroughs, now))) as Map<String, dynamic>;

  List<Map<String, dynamic>> listOf(Object? list) => (list! as List).cast<Map<String, dynamic>>();

  test('GIVEN plays WHEN exporting THEN every number leads somewhere', () {
    final json = export(exporter());
    Set<int> idsOf(String key) => listOf(json[key]).map((entry) => entry['id'] as int).toSet();
    final plays = listOf(json['plays']);
    expect(plays, hasLength(24));
    expect(idsOf('players'), hasLength(3));
    expect(idsOf('games'), hasLength(4));
    for (final play in plays) {
      expect(idsOf('games'), contains(play['gameRefId']));
      expect(idsOf('locations'), contains(play['locationRefId']));
      for (final score in listOf(play['playerScores'])) {
        expect(idsOf('players'), contains(score['playerRefId']));
        expect(score['score'], isA<String>());
      }
    }
    final me = (json['userInfo'] as Map<String, dynamic>)['meRefId'];
    expect(
      listOf(json['players']).firstWhere((player) => player['id'] == me)['name'],
      'Alex',
    );
    // Every play, game and player can be told apart
    final uuids = [
      for (final key in ['plays', 'games', 'players', 'locations'])
        ...listOf(json[key]).map((entry) => entry['uuid']),
    ];
    expect(uuids.toSet(), hasLength(uuids.length));
    expect(
      uuids,
      everyElement(matches(RegExp(r'^[0-9A-F]{8}(-[0-9A-F]{4}){3}-[0-9A-F]{12}$'))),
    );
  });

  test('GIVEN one play WHEN exporting THEN it says who has won and how', () {
    final json = export(exporter());
    final play = listOf(json['plays'])
        .firstWhere((play) => play['uuid'] == BgStatsExporter.uuidOf('play', 'play0'));
    expect(play['playDate'], matches(RegExp(r'^\d{4}-\d\d-\d\d \d\d:\d\d:\d\d$')));
    expect(play['modificationDate'], '2026-12-31 19:05:09');
    expect(play['durationMin'], 60);
    // 40 against 51
    final scores = listOf(play['playerScores']);
    expect(scores.map((score) => score['score']), ['40', '51']);
    expect(scores.map((score) => score['winner']), [false, true]);
    expect(scores.map((score) => score['rank']), [2, 1]);
    expect(scores.map((score) => score['startPlayer']), [false, true]);
    expect(play['manualWinner'], isFalse);

    final games = listOf(json['games']);
    final expansion = listOf(play['expansionPlays']).single['gameRefId'];
    final dominion = games.firstWhere((game) => game['id'] == expansion);
    expect(dominion['bggId'], 36218);
    expect(dominion['name'], 'Dominion');
    expect(games.firstWhere((game) => game['name'] == 'Fewest Points')['highestWins'], isFalse);
    expect(games.firstWhere((game) => game['name'] == 'Together')['cooperative'], isTrue);
    // Everybody is new only once
    final firstPlays = listOf(json['plays'])
        .expand((play) => listOf(play['playerScores'])
            .where((score) => score['newPlayer'] as bool)
            .map((score) => (play['gameRefId'], score['playerRefId'])))
        .toList();
    expect(firstPlays.toSet(), hasLength(firstPlays.length));
  });

  test('GIVEN a tie with a winner WHEN exporting THEN the winner is set by hand', () {
    final scores = [
      for (final score in data.scores)
        score.playthroughId == 'play0'
            ? score.copyWith(
                scoreGameResult: ScoreGameResult(
                  points: 12.5,
                  place: score.playerId == 'alex' ? 1 : 2,
                  tiebreakerType: ScoreTiebreakerType.place,
                ),
              )
            : score,
    ];
    final play = listOf(export(exporter(scores: scores))['plays'])
        .firstWhere((play) => play['uuid'] == BgStatsExporter.uuidOf('play', 'play0'));
    expect(listOf(play['playerScores']).map((score) => score['score']), ['12.5', '12.5']);
    expect(listOf(play['playerScores']).map((score) => score['winner']), [true, false]);
    expect(play['manualWinner'], isTrue);
  });

  test('GIVEN notes WHEN exporting again THEN the play is still the same one', () {
    final playthrough = data.playthroughs.first.copyWith(notes: [
      PlaythroughNote(id: '1', text: 'Close game ', createdAt: now),
      PlaythroughNote(id: '2', text: 'Rematch', createdAt: now),
    ]);
    final first = exporter().export([data.playthroughs.first], now);
    final second = exporter().export([playthrough], now.add(const Duration(days: 1)));
    final play = listOf(second['plays']).single;
    expect(play['comments'], 'Close game\n\nRematch');
    expect(play['uuid'], listOf(first['plays']).single['uuid']);
  });
}
