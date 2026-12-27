import 'package:board_games_companion/models/hive/board_game_details.dart';
import 'package:board_games_companion/models/hive/player.dart';
import 'package:board_games_companion/models/hive/playthrough.dart';
import 'package:board_games_companion/models/hive/score.dart';
import 'package:board_games_companion/models/hive/score_game_results.dart';
import 'package:board_games_companion/models/play_stats_filter.dart';
import 'package:board_games_companion/utilities/period_review_calculator.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const games = {
    'old': BoardGameDetails(id: 'old', name: 'Old'),
    'new': BoardGameDetails(id: 'new', name: 'New'),
  };
  const players = {
    'a': Player(id: 'a', name: 'A'),
    'b': Player(id: 'b', name: 'B'),
  };
  final playthroughs = <Playthrough>[];
  final scores = <Score>[];

  void addPlay(String gameId, DateTime start, double pointsOfA, double pointsOfB, int minutes) {
    final id = '${playthroughs.length}';
    playthroughs.add(Playthrough(
      id: id,
      boardGameId: gameId,
      playerIds: const ['a', 'b'],
      scoreIds: const [],
      startDate: start,
      endDate: start.add(Duration(minutes: minutes)),
    ));
    for (final (playerId, points, place) in [
      ('a', pointsOfA, pointsOfA > pointsOfB ? 1 : 2),
      ('b', pointsOfB, pointsOfB > pointsOfA ? 1 : 2),
    ]) {
      scores.add(Score(
        id: '$id$playerId',
        playerId: playerId,
        boardGameId: gameId,
        playthroughId: id,
        scoreGameResult: ScoreGameResult(points: points, place: place),
      ));
    }
  }

  addPlay('old', DateTime(2024, 5, 1, 20), 50, 40, 60);
  addPlay('old', DateTime(2025, 1, 5, 20), 60, 40, 60);
  addPlay('new', DateTime(2025, 3, 7, 18), 10, 5, 30);
  addPlay('new', DateTime(2025, 3, 7, 21), 12, 5, 200);
  addPlay('old', DateTime(2025, 6, 1, 20), 20, 45, 60);

  PeriodReview? review(int year, {String? playerId}) => calculatePeriodReview(
        playerId: playerId,
        playthroughs: playthroughs.where((play) => const PlayStatsFilter()
            .withYear(year)
            .matches(play, games[play.boardGameId], DateTime(2026))),
        allPlaythroughs: playthroughs,
        scores: scores,
        boardGamesById: games,
        playersById: players,
      );

  test('GIVEN a year WHEN summing it up for a player THEN everything adds up', () {
    final result = review(2025, playerId: 'a')!;
    expect(result.totalPlays, 4);
    expect(result.playtime, const Duration(minutes: 350));
    expect(result.differentGames, 2);
    expect(result.daysWithPlays, 3);
    expect(result.newGames.map((game) => game.id), ['new']);
    expect(result.longestWinStreak, 3);
    expect(result.beatenRecords.map((game) => game.id), ['old']);
    expect(result.busiestDay, (day: DateTime(2025, 3, 7), plays: 2));
    expect(result.longestPlay.duration, const Duration(minutes: 200));
    expect(result.companions.single.count, 4);
    expect(result.playsByMonth, [1, 0, 2, 0, 0, 1, 0, 0, 0, 0, 0, 0]);
  });

  test('GIVEN a year WHEN summing it up for everyone THEN the best players are listed', () {
    final result = review(2025)!;
    expect(result.champions.map((champion) => (champion.player.id, champion.count)), [
      ('a', 3),
      ('b', 1),
    ]);
    expect(result.companions, hasLength(2));
    expect(result.longestWinStreak, isNull);
  });

  test('GIVEN a year without plays WHEN summing it up THEN there is nothing to show', () {
    expect(review(2023), isNull);
  });
}
