import 'package:collection/collection.dart';
import 'package:flutter/foundation.dart';

import '../common/enums/game_family.dart';
import 'hive/board_game_details.dart';
import 'hive/player.dart';
import 'hive/playthrough.dart';

/// The points of somebody in one play.
@immutable
class HighScore {
  const HighScore({required this.player, required this.playthrough, required this.points});

  final Player player;
  final Playthrough playthrough;
  final double points;

  DateTime get time => playthrough.startDate;

  String get pointsFormatted => points.toStringAsFixed(0);
}

/// Every score of a game, best first. Whoever got there earlier wins a tie.
@immutable
class GameHighScores {
  GameHighScores({
    required this.boardGame,
    required this.numberOfPlays,
    required Iterable<HighScore> scores,
  })  : assert(scores.isNotEmpty, 'A game without scores has no record'),
        scores = scores.sorted((score, other) {
          final comparison = _isLowest(boardGame)
              ? score.points.compareTo(other.points)
              : other.points.compareTo(score.points);
          return comparison != 0 ? comparison : score.time.compareTo(other.time);
        });

  static bool _isLowest(BoardGameDetails boardGame) =>
      boardGame.settings?.gameFamily == GameFamily.LowestScore;

  final BoardGameDetails boardGame;
  final int numberOfPlays;
  final List<HighScore> scores;

  HighScore get record => scores.first;

  HighScore? bestOf(String playerId) =>
      scores.firstWhereOrNull((score) => score.player.id == playerId);

  /// The best score of every player.
  List<HighScore> get bestPerPlayer {
    final playerIds = <String>{};
    return scores.where((score) => playerIds.add(score.player.id)).toList();
  }

  bool isHeldBy(String playerId) => record.player.id == playerId;

  double gapOf(HighScore score) => (record.points - score.points).abs();

  /// Compared with the record, as the games have nothing else in common.
  double relativeGapOf(HighScore score) =>
      gapOf(score) / (record.points == 0 ? 1 : record.points.abs());
}
