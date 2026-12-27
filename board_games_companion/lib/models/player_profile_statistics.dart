import 'package:flutter/foundation.dart';

import 'hive/board_game_details.dart';
import 'hive/player.dart';
import 'hive/playthrough.dart';

/// All-time statistics of a single player across every game recorded in the app.
///
/// See the "Statistics" section of CONTEXT.md for the vocabulary used here.
@immutable
class PlayerProfileStatistics {
  const PlayerProfileStatistics({
    required this.totalPlays,
    required this.totalPlaytimeInSeconds,
    required this.differentGamesPlayed,
    required this.lastTimePlayed,
    required this.competitiveRecord,
    required this.coopRecord,
    required this.games,
    required this.headToHeadRecords,
    required this.playsPerMonth,
    required this.playsPerYear,
    this.startingRecord = const WinRecord(),
    this.rival,
    this.nemesis,
    this.buddy,
  });

  final int totalPlays;
  final int totalPlaytimeInSeconds;
  final int differentGamesPlayed;
  final DateTime lastTimePlayed;

  final WinRecord competitiveRecord;
  final WinRecord coopRecord;

  /// Competitive plays in which the player went first.
  final WinRecord startingRecord;

  /// Sorted by the number of plays, most played first.
  final List<PlayerGameStatistics> games;

  /// Sorted by the number of shared plays, most shared first.
  final List<HeadToHeadRecord> headToHeadRecords;

  /// The last twelve months, oldest first, including the months without any plays.
  final List<PeriodPlays> playsPerMonth;

  /// Years with at least one play, most recent first.
  final List<PeriodPlays> playsPerYear;

  final HeadToHeadRecord? rival;
  final HeadToHeadRecord? nemesis;
  final HeadToHeadRecord? buddy;

  int get totalWins => competitiveRecord.wins + coopRecord.wins;
}

/// Wins out of the plays that had a recorded result.
@immutable
class WinRecord {
  const WinRecord({this.wins = 0, this.plays = 0});

  final int wins;
  final int plays;

  bool get hasPlays => plays > 0;

  double get winRate => hasPlays ? wins / plays : 0;

  WinRecord add({required bool isWin}) => WinRecord(wins: wins + (isWin ? 1 : 0), plays: plays + 1);
}

@immutable
class PlayerGameStatistics {
  const PlayerGameStatistics({
    required this.boardGame,
    required this.totalPlays,
    required this.record,
    this.totalPlaytimeInSeconds = 0,
    this.bestScore,
    this.averageScore,
    this.lastTimePlayed,
  });

  final BoardGameDetails boardGame;
  final int totalPlays;
  final DateTime? lastTimePlayed;
  final int totalPlaytimeInSeconds;
  final WinRecord record;

  /// The highest or the lowest score, depending on the settings of the game.
  final double? bestScore;
  final double? averageScore;

  String? get bestScoreFormatted => bestScore?.toStringAsFixed(bestScore! % 1 == 0 ? 0 : 1);

  String? get averageScoreFormatted =>
      averageScore?.toStringAsFixed(boardGame.settings?.averageScorePrecision ?? 0);
}

/// [wins], [losses] and [ties] are counted a pair at a time, within the competitive plays only.
/// [sharedPlays] counts plays of any kind.
@immutable
class HeadToHeadRecord {
  const HeadToHeadRecord({
    required this.opponent,
    this.wins = 0,
    this.losses = 0,
    this.ties = 0,
    this.sharedPlays = 0,
  });

  final Player opponent;
  final int wins;
  final int losses;
  final int ties;
  final int sharedPlays;

  int get competitivePlays => wins + losses + ties;
}

/// The outcome of a single play for a single player.
@immutable
class PlayResult {
  const PlayResult({
    required this.isCoop,
    required this.isWin,
    this.place,
    this.numberOfRankedPlayers,
  });

  final bool isCoop;
  final bool isWin;

  /// One based, null for co-op plays.
  final int? place;
  final int? numberOfRankedPlayers;
}

@immutable
class PlayerPlay {
  const PlayerPlay({
    required this.playthrough,
    required this.boardGame,
    required this.opponents,
    required this.result,
    required this.score,
  });

  final Playthrough playthrough;

  /// Null when the game has been removed from the app.
  final BoardGameDetails? boardGame;
  final List<Player> opponents;

  /// Null when the result wasn't recorded or there was nobody to play against.
  final PlayResult? result;
  final String? score;
}

enum RankingMetric { wins, winRate, plays, differentGames, playtime, bestScore, averageScore }

@immutable
class PlayerRanking {
  const PlayerRanking({
    required this.rank,
    required this.player,
    required this.statistics,
    required this.value,
  });

  /// Players with the same value share the same rank.
  final int rank;
  final Player player;
  final PlayerProfileStatistics statistics;
  final num value;
}

@immutable
class PeriodPlays {
  const PeriodPlays({required this.start, required this.plays});

  final DateTime start;
  final int plays;
}
