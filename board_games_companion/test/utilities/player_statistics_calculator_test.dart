import 'package:board_games_companion/common/enums/game_classification.dart';
import 'package:board_games_companion/common/enums/game_family.dart';
import 'package:board_games_companion/common/enums/playthrough_status.dart';
import 'package:board_games_companion/models/hive/board_game_details.dart';
import 'package:board_games_companion/models/hive/board_game_settings.dart';
import 'package:board_games_companion/models/hive/no_score_game_result.dart';
import 'package:board_games_companion/models/hive/player.dart';
import 'package:board_games_companion/models/hive/playthrough.dart';
import 'package:board_games_companion/models/hive/score.dart';
import 'package:board_games_companion/models/hive/score_game_results.dart';
import 'package:board_games_companion/models/player_profile_statistics.dart';
import 'package:board_games_companion/utilities/player_statistics_calculator.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const highest = 'highest';
  const lowest = 'lowest';
  const coop = 'coop';
  const boardGamesById = {
    highest: BoardGameDetails(id: highest, name: 'Highest'),
    lowest: BoardGameDetails(
      id: lowest,
      name: 'Lowest',
      settings: BoardGameSettings(gameFamily: GameFamily.LowestScore),
    ),
    coop: BoardGameDetails(
      id: coop,
      name: 'Coop',
      settings: BoardGameSettings(
        gameFamily: GameFamily.Cooperative,
        gameClassification: GameClassification.NoScore,
      ),
    ),
  };
  const playersById = {
    'me': Player(id: 'me', name: 'Me'),
    'ann': Player(id: 'ann', name: 'Ann', isDeleted: true),
    'bob': Player(id: 'bob', name: 'Bob'),
  };
  final now = DateTime(2026, 12, 27);

  late List<Playthrough> playthroughs;
  late List<Score> scores;

  setUp(() {
    playthroughs = [];
    scores = [];
  });

  void addPlay(
    String boardGameId,
    Map<String, double?> points, {
    Map<String, int> places = const {},
    CooperativeGameResult? coopResult,
    DateTime? startDate,
  }) {
    final id = 'play${playthroughs.length}';
    final start = startDate ?? DateTime(2026, 12, 20, 20);
    playthroughs.add(Playthrough(
      id: id,
      boardGameId: boardGameId,
      playerIds: points.keys.toList(),
      scoreIds: const [],
      startDate: start,
      endDate: start.add(const Duration(hours: 1)),
      status: PlaythroughStatus.Finished,
    ));
    for (final entry in points.entries) {
      scores.add(Score(
        id: '$id${entry.key}',
        playerId: entry.key,
        boardGameId: boardGameId,
        playthroughId: id,
        scoreGameResult: ScoreGameResult(points: entry.value, place: places[entry.key]),
        noScoreGameResult:
            coopResult == null ? null : NoScoreGameResult(cooperativeGameResult: coopResult),
      ));
    }
  }

  PlayerProfileStatistics? calculate() => calculatePlayerProfileStatistics(
        playerId: 'me',
        finishedPlaythroughs: playthroughs,
        scores: scores,
        boardGamesById: boardGamesById,
        playersById: playersById,
        now: now,
      );

  group('GIVEN player statistics ', () {
    test('WHEN the player has no plays THEN there are no statistics', () {
      addPlay(highest, {'ann': 1, 'bob': 2});
      expect(calculate(), isNull);
    });

    test('WHEN plays have no places THEN winners come from the points and the game family', () {
      addPlay(highest, {'me': 10, 'ann': 5});
      addPlay(lowest, {'me': 10, 'ann': 5});
      final statistics = calculate()!;
      expect(statistics.competitiveRecord.wins, 1);
      expect(statistics.competitiveRecord.plays, 2);
      expect(statistics.totalPlaytimeInSeconds, 2 * Duration.secondsPerHour);
    });

    test('WHEN places are recorded THEN they win over the points', () {
      addPlay(highest, {'me': 10, 'ann': 10}, places: {'me': 2, 'ann': 1});
      expect(calculate()!.competitiveRecord.wins, 0);
    });

    test('WHEN first place is tied THEN it counts as a win and as a head-to-head tie', () {
      addPlay(highest, {'me': 10, 'ann': 10, 'bob': 3});
      final statistics = calculate()!;
      expect(statistics.competitiveRecord.wins, 1);
      final ann = statistics.headToHeadRecords.firstWhere((r) => r.opponent.id == 'ann');
      expect([ann.wins, ann.losses, ann.ties], [0, 0, 1]);
    });

    test('WHEN a play is co-op THEN it only counts towards the co-op record', () {
      addPlay(coop, {'me': null, 'ann': null}, coopResult: CooperativeGameResult.win);
      final statistics = calculate()!;
      expect(statistics.coopRecord.wins, 1);
      expect(statistics.competitiveRecord.hasPlays, isFalse);
      expect(statistics.headToHeadRecords.single.competitivePlays, 0);
      expect(statistics.buddy!.opponent.id, 'ann');
      expect(statistics.rival, isNull);
    });

    test('WHEN a play is solo or has no result THEN it is a play but not a win or a loss', () {
      addPlay(highest, {'me': 10});
      addPlay(highest, {'me': null, 'ann': null});
      final statistics = calculate()!;
      expect(statistics.totalPlays, 2);
      expect(statistics.competitiveRecord.hasPlays, isFalse);
    });

    test('WHEN there are at least 3 shared plays THEN rival and nemesis are found', () {
      for (var i = 0; i < 3; i++) {
        addPlay(highest, {'me': 5, 'ann': 1, 'bob': 9});
      }
      final statistics = calculate()!;
      expect(statistics.rival!.opponent.id, 'ann');
      expect(statistics.rival!.wins, 3);
      expect(statistics.nemesis!.opponent.id, 'bob');
      expect(statistics.nemesis!.losses, 3);
    });

    test('WHEN there are less than 3 shared plays THEN there is no rival or nemesis', () {
      addPlay(highest, {'me': 5, 'ann': 1, 'bob': 9});
      addPlay(highest, {'me': 5, 'ann': 1, 'bob': 9});
      expect(calculate()!.rival, isNull);
      expect(calculate()!.nemesis, isNull);
    });

    test('WHEN plays span over years THEN they are split into months and years', () {
      addPlay(highest, {'me': 1, 'ann': 2}, startDate: DateTime(2024, 12, 5));
      addPlay(highest, {'me': 1, 'ann': 2}, startDate: DateTime(2026, 1, 5));
      addPlay(lowest, {'me': 1, 'ann': 2}, startDate: DateTime(2026, 12, 5));
      final statistics = calculate()!;
      expect(statistics.playsPerMonth.length, 12);
      expect(statistics.playsPerMonth.first.start, DateTime(2026));
      expect(statistics.playsPerMonth.first.plays, 1);
      expect(statistics.playsPerMonth.last.plays, 1);
      expect(statistics.playsPerYear.map((y) => [y.start.year, y.plays]), [
        [2026, 2],
        [2024, 1],
      ]);
      expect(statistics.games.first.boardGame.id, highest);
    });
  });
}
