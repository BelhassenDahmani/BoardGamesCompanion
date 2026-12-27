import 'package:collection/collection.dart';
import 'package:flutter/foundation.dart';

import '../common/enums/game_family.dart';
import '../models/hive/board_game_details.dart';
import '../models/hive/player.dart';
import '../models/hive/playthrough.dart';
import '../models/hive/score.dart';
import '../models/play_stats_filter.dart';
import 'player_statistics_calculator.dart';

typedef GamePlays = ({BoardGameDetails boardGame, int plays});
typedef PlayerCount = ({Player player, int count});

/// What happened at the table within a period, for one player or for everyone.
@immutable
class PeriodReview {
  const PeriodReview({
    required this.totalPlays,
    required this.playtime,
    required this.differentGames,
    required this.daysWithPlays,
    required this.newGames,
    required this.topGames,
    required this.companions,
    required this.champions,
    required this.longestWinStreak,
    required this.beatenRecords,
    required this.busiestDay,
    required this.longestPlay,
    required this.playsByMonth,
    required this.playsByYear,
  });

  final int totalPlays;
  final Duration playtime;
  final int differentGames;
  final int daysWithPlays;

  /// Games played for the very first time.
  final List<BoardGameDetails> newGames;

  /// Most played first.
  final List<GamePlays> topGames;

  /// Players with the number of plays. For one player, only the plays together.
  final List<PlayerCount> companions;

  /// Players with the number of wins, solo plays don't count.
  final List<PlayerCount> champions;

  /// Null for everyone, only a single player can have a streak.
  final int? longestWinStreak;

  /// Games in which the player beat their own best score from before the period.
  final List<BoardGameDetails> beatenRecords;
  final ({DateTime day, int plays}) busiestDay;
  final ({BoardGameDetails? boardGame, Duration duration}) longestPlay;

  /// Twelve numbers, from January to December.
  final List<int> playsByMonth;
  final Map<int, int> playsByYear;
}

/// Returns null when nothing was played. [playthroughs] are the ones from the period, and
/// [allPlaythroughs] tell what was already known before it.
PeriodReview? calculatePeriodReview({
  required String? playerId,
  required Iterable<Playthrough> playthroughs,
  required Iterable<Playthrough> allPlaythroughs,
  required Iterable<Score> scores,
  required Map<String, BoardGameDetails> boardGamesById,
  required Map<String, Player> playersById,
}) {
  bool isRelevant(Playthrough play) => playerId == null || play.playerIds.contains(playerId);
  final plays = playthroughs
      .where((play) => isRelevant(play))
      .sorted((play, otherPlay) => play.startDate.compareTo(otherPlay.startDate));
  if (plays.isEmpty) {
    return null;
  }

  Duration durationOf(Playthrough play) =>
      (play.endDate ?? play.startDate).difference(play.startDate);
  final earlierPlays = allPlaythroughs
      .where((play) => isRelevant(play) && play.startDate.isBefore(plays.first.startDate))
      .toList();
  final earlierGameIds = earlierPlays.map((play) => play.boardGameId).toSet();
  final scoresByPlayId = groupBy(scores, (Score score) => score.playthroughId);

  final playsByGameId = <String, int>{};
  final playsByDay = <DateTime, int>{};
  final playsByMonth = List.filled(DateTime.monthsPerYear, 0);
  final playsByYear = <int, int>{};
  final companionPlays = <String, int>{};
  final winsByPlayerId = <String, int>{};
  var streak = 0;
  var longestStreak = 0;
  for (final play in plays) {
    final date = play.startDate.toLocal();
    final boardGame = boardGamesById[play.boardGameId];
    playsByGameId.update(play.boardGameId, (count) => count + 1, ifAbsent: () => 1);
    playsByDay.update(
      DateTime(date.year, date.month, date.day),
      (count) => count + 1,
      ifAbsent: () => 1,
    );
    playsByMonth[date.month - 1]++;
    playsByYear.update(date.year, (count) => count + 1, ifAbsent: () => 1);

    for (final id in play.playerIds.toSet()) {
      if (id != playerId) {
        companionPlays.update(id, (count) => count + 1, ifAbsent: () => 1);
      }

      final result = calculatePlayResult(id, scoresByPlayId[play.id] ?? const [], boardGame);
      if (result == null) {
        continue;
      }
      if (result.isWin) {
        winsByPlayerId.update(id, (count) => count + 1, ifAbsent: () => 1);
      }
      if (id == playerId) {
        streak = result.isWin ? streak + 1 : 0;
        longestStreak = streak > longestStreak ? streak : longestStreak;
      }
    }
  }

  final busiestDay = maxBy(playsByDay.entries, (day) => day.value)!;
  final longestPlay = maxBy(plays, durationOf)!;
  return PeriodReview(
    totalPlays: plays.length,
    playtime: plays.map(durationOf).reduce((total, duration) => total + duration),
    differentGames: playsByGameId.length,
    daysWithPlays: playsByDay.length,
    newGames: playsByGameId.keys
        .where((id) => !earlierGameIds.contains(id))
        .map((id) => boardGamesById[id])
        .nonNulls
        .toList(),
    topGames: [
      for (final entry in _sortedByCount(playsByGameId))
        if (boardGamesById.containsKey(entry.key))
          (boardGame: boardGamesById[entry.key]!, plays: entry.value),
    ],
    companions: _toPlayerCounts(companionPlays, playersById),
    champions: _toPlayerCounts(winsByPlayerId, playersById),
    longestWinStreak: playerId == null ? null : longestStreak,
    beatenRecords: playerId == null
        ? const []
        : _beatenRecords(playerId, plays, earlierPlays, scoresByPlayId, boardGamesById),
    busiestDay: (day: busiestDay.key, plays: busiestDay.value),
    longestPlay: (
      boardGame: boardGamesById[longestPlay.boardGameId],
      duration: durationOf(longestPlay),
    ),
    playsByMonth: playsByMonth,
    playsByYear: playsByYear,
  );
}

List<BoardGameDetails> _beatenRecords(
  String playerId,
  List<Playthrough> plays,
  List<Playthrough> earlierPlays,
  Map<String?, List<Score>> scoresByPlayId,
  Map<String, BoardGameDetails> boardGamesById,
) {
  List<double> pointsIn(List<Playthrough> playthroughs, String boardGameId) => playthroughs
      .where((play) => play.boardGameId == boardGameId)
      .expand((play) => scoresByPlayId[play.id] ?? const <Score>[])
      .where((score) => score.playerId == playerId)
      .map((score) => score.score)
      .nonNulls
      .toList();

  final beatenRecords = <BoardGameDetails>[];
  for (final boardGameId in plays.map((play) => play.boardGameId).toSet()) {
    final boardGame = boardGamesById[boardGameId];
    if (boardGame == null || isCoopGame(boardGame)) {
      continue;
    }

    final points = pointsIn(plays, boardGameId);
    final earlierPoints = pointsIn(earlierPlays, boardGameId);
    if (points.isEmpty || earlierPoints.isEmpty) {
      continue;
    }

    final isBeaten = boardGame.settings?.gameFamily == GameFamily.LowestScore
        ? points.min < earlierPoints.min
        : points.max > earlierPoints.max;
    if (isBeaten) {
      beatenRecords.add(boardGame);
    }
  }

  return beatenRecords;
}

List<MapEntry<String, int>> _sortedByCount(Map<String, int> counts) => counts.entries
    .sorted((entry, otherEntry) => otherEntry.value.compareTo(entry.value));

List<PlayerCount> _toPlayerCounts(Map<String, int> counts, Map<String, Player> playersById) => [
      for (final entry in _sortedByCount(counts))
        if (playersById.containsKey(entry.key))
          (player: playersById[entry.key]!, count: entry.value),
    ];
