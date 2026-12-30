import 'dart:math';

import 'package:collection/collection.dart';
import 'package:flutter/foundation.dart';

import '../common/enums/game_family.dart';
import '../models/community/community_models.dart';
import '../models/community/shared_play.dart';
import '../models/hive/score.dart';
import '../models/player_profile_statistics.dart';
import 'game_champions_calculator.dart';
import 'player_statistics_calculator.dart';
import 'shared_plays_converter.dart';

/// How good a member is at one game.
@immutable
class GameRecord {
  const GameRecord({
    required this.user,
    required this.plays,
    required this.record,
    this.average,
    this.best,
    this.isLowest = false,
  });

  final CommunityUser user;
  final int plays;
  final WinRecord record;

  /// Null without any points.
  final double? average;
  final double? best;

  /// Whether the lowest score wins.
  final bool isLowest;
}

/// Everybody who has played the game, whoever wins the most often first.
List<GameRecord> compareAtGame(Iterable<SharedPlay> plays, String gameName) {
  final converted = ConvertedSharedPlays(plays);
  final key = championKeyOf(gameName);
  // The same game may have another name, in another language for instance
  final gameIds = {
    for (final boardGame in converted.boardGamesById.values)
      if (championKeyOf(boardGame.name) == key) boardGame.id,
    for (final play in plays)
      if (championKeyOf(play.gameName) == key) play.gameId,
  };
  final scoresByPlayId = groupBy(converted.scores, (Score score) => score.playthroughId);
  final playsByUserId = <String, int>{};
  final recordsByUserId = <String, WinRecord>{};
  final pointsByUserId = <String, List<double>>{};
  var isLowest = false;
  for (final playthrough in converted.playthroughs) {
    if (!gameIds.contains(playthrough.boardGameId)) {
      continue;
    }

    final boardGame = converted.boardGamesById[playthrough.boardGameId];
    isLowest = boardGame?.settings?.gameFamily == GameFamily.LowestScore;
    final scores = scoresByPlayId[playthrough.id] ?? const <Score>[];
    for (final userId in playthrough.playerIds.where(converted.playersById.containsKey)) {
      playsByUserId.update(userId, (plays) => plays + 1, ifAbsent: () => 1);
      final result = calculatePlayResult(userId, scores, boardGame);
      if (result != null) {
        recordsByUserId[userId] =
            (recordsByUserId[userId] ?? const WinRecord()).add(isWin: result.isWin);
      }
      final points = scores.firstWhereOrNull((score) => score.playerId == userId)?.score;
      if (points != null) {
        pointsByUserId.putIfAbsent(userId, () => []).add(points);
      }
    }
  }

  return [
    for (final MapEntry(key: userId, value: plays) in playsByUserId.entries)
      GameRecord(
        user: CommunityUser(id: userId, username: converted.playersById[userId]!.name ?? ''),
        plays: plays,
        record: recordsByUserId[userId] ?? const WinRecord(),
        average: pointsByUserId[userId]?.average,
        best: pointsByUserId[userId]?.reduce(isLowest ? min : max),
        isLowest: isLowest,
      ),
  ]..sort((record, other) {
      final comparison = other.record.winRate.compareTo(record.record.winRate);
      return comparison != 0 ? comparison : other.plays.compareTo(record.plays);
    });
}
