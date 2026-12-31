import 'package:collection/collection.dart';
import 'package:flutter/foundation.dart';
import 'package:intl/intl.dart';
import 'package:uuid/uuid.dart';

import '../common/enums/game_family.dart';
import '../models/hive/board_game_details.dart';
import '../models/hive/player.dart';
import '../models/hive/playthrough.dart';
import '../models/hive/score.dart';
import '../models/play_stats_filter.dart';
import '../models/player_profile_statistics.dart';
import 'player_statistics_calculator.dart';

/// Makes the content of a file that the app Board Game Stats can import.
///
/// The names of the fields come from https://www.bgstatsapp.com/help/BGStatsExport.json, the
/// example of its developer. A play that is exported again keeps its uuid, so that Board Game
/// Stats replaces it instead of adding it twice.
class BgStatsExporter {
  BgStatsExporter({
    required this.playersById,
    required this.boardGamesById,
    required Iterable<Score> scores,
    required Iterable<Playthrough> everyPlaythrough,
    this.firstPlayerIds = const {},
    this.expansionIds = const {},
    this.myPlayerId,
  }) : _scores = groupBy(scores, (score) => score.playthroughId) {
    for (final playthrough
        in everyPlaythrough.sortedBy((playthrough) => playthrough.startDate)) {
      for (final playerId in playthrough.playerIds) {
        _firstPlays.putIfAbsent((playthrough.boardGameId, playerId), () => playthrough.id);
      }
    }
  }

  static const String _location = 'TN Dice Companion';
  static const String _namespace = 'f0f2a7c4-5b0e-4a43-9d0c-6f1d1c6e7a18';

  /// Without a time zone, it's the time where the phone is.
  static final DateFormat _dateFormat = DateFormat('yyyy-MM-dd HH:mm:ss', 'en');

  final Map<String, Player> playersById;
  final Map<String, BoardGameDetails> boardGamesById;
  final Map<String, String> firstPlayerIds;
  final Map<String, List<String>> expansionIds;
  final String? myPlayerId;
  final Map<String?, List<Score>> _scores;

  /// The first time that somebody has played a game.
  final Map<(String, String), String> _firstPlays = {};

  @visibleForTesting
  static String uuidOf(String kind, String id) =>
      const Uuid().v5(_namespace, '$kind $id').toUpperCase();

  /// Plays of games that aren't in the app any more are left out.
  Map<String, dynamic> export(Iterable<Playthrough> playthroughs, DateTime now) {
    final exported = playthroughs
        .where((playthrough) => boardGamesById.containsKey(playthrough.boardGameId))
        .sortedBy((playthrough) => playthrough.startDate);
    final modifiedAt = _dateFormat.format(now);

    // Inside of the file everything is known by a number
    final playerNumbers = <String, int>{};
    final gameNumbers = <String, int>{};
    int numberOf(Map<String, int> numbers, String id) =>
        numbers.putIfAbsent(id, () => numbers.length + 1);
    final plays = [
      for (final playthrough in exported)
        _playOf(
          playthrough,
          modifiedAt,
          (id) => numberOf(playerNumbers, id),
          (id) => numberOf(gameNumbers, id),
        ),
    ];

    return {
      'challenges': <dynamic>[],
      'userInfo': {
        if (playerNumbers[myPlayerId] case final number?) 'meRefId': number,
      },
      'games': [
        for (final entry in gameNumbers.entries)
          _gameOf(boardGamesById[entry.key]!, entry.value, modifiedAt),
      ],
      'plays': plays,
      'locations': [
        {
          'id': 1,
          'uuid': uuidOf('location', _location),
          'name': _location,
          'modificationDate': modifiedAt,
        },
      ],
      'players': [
        for (final entry in playerNumbers.entries) _playerOf(entry.key, entry.value, modifiedAt),
      ],
    };
  }

  Map<String, dynamic> _playerOf(String id, int number, String modifiedAt) {
    final player = playersById[id];
    final name = player?.name?.trim() ?? '';
    return {
      'id': number,
      'uuid': uuidOf('player', id),
      'name': name.isEmpty ? '?' : name,
      'isAnonymous': false,
      'modificationDate': modifiedAt,
      if (player?.bggName case final bggName? when bggName.isNotEmpty) 'bggUsername': bggName,
    };
  }

  Map<String, dynamic> _gameOf(BoardGameDetails game, int number, String modifiedAt) {
    // Games that the user has created have another kind of id
    final bggId = game.isCreatedByUser ? 0 : int.tryParse(game.id) ?? 0;
    final photo = game.thumbnailUrl ?? '';
    final isExpansion = game.isExpansion ?? false;
    return {
      'id': number,
      'uuid': uuidOf('game', game.id),
      'name': game.name,
      'bggId': bggId,
      if (bggId > 0) ...{
        'bggName': game.name,
        'bggYear': game.yearPublished ?? 0,
      },
      'cooperative': isCoopGame(game),
      'highestWins': game.settings?.gameFamily != GameFamily.LowestScore,
      'noPoints': isCoopGame(game),
      'usesTeams': false,
      'isBaseGame': isExpansion ? 0 : 1,
      'isExpansion': isExpansion ? 1 : 0,
      'urlThumb': photo.startsWith('http') ? photo : '',
      'designers': game.desingers.map((designer) => designer.name).join(', '),
      'modificationDate': modifiedAt,
    };
  }

  Map<String, dynamic> _playOf(
    Playthrough playthrough,
    String modifiedAt,
    int Function(String playerId) playerNumberOf,
    int Function(String gameId) gameNumberOf,
  ) {
    final game = boardGamesById[playthrough.boardGameId];
    final scores = _scores[playthrough.id] ?? const <Score>[];
    final results = {
      for (final playerId in playthrough.playerIds)
        playerId: calculatePlayResult(playerId, scores, game),
    };
    final expansions = (expansionIds[playthrough.id] ?? const <String>[])
        .where(boardGamesById.containsKey)
        .toList();
    final notes = (playthrough.notes ?? const []).map((note) => note.text.trim());
    final startedAt = _dateFormat.format(playthrough.startDate.toLocal());
    return {
      'uuid': uuidOf('play', playthrough.id),
      'modificationDate': modifiedAt,
      'entryDate': startedAt,
      'playDate': startedAt,
      'durationMin': playthrough.endDate == null
          ? 0
          : playthrough.endDate!
              .difference(playthrough.startDate)
              .inMinutes
              .clamp(0, Duration.minutesPerDay * 30),
      'gameRefId': gameNumberOf(playthrough.boardGameId),
      if (expansions.isNotEmpty)
        'expansionPlays': [
          for (final id in expansions) {'gameRefId': gameNumberOf(id), 'bggPlayId': 0},
        ],
      'locationRefId': 1,
      if (notes.isNotEmpty) 'comments': notes.where((note) => note.isNotEmpty).join('\n\n'),
      'ignored': false,
      'manualWinner': _isWinnerSetByHand(game, scores, results),
      'usesTeams': false,
      'rating': 0,
      'rounds': 0,
      'scoringSetting': 0,
      'bggId': 0,
      'nemestatsId': 0,
      'playImages': '[]',
      'playerScores': [
        for (final (index, playerId) in playthrough.playerIds.indexed)
          {
            'playerRefId': playerNumberOf(playerId),
            'seatOrder': index,
            'score': _pointsOf(playerId, scores, game),
            'winner': results[playerId]?.isWin ?? false,
            'rank': results[playerId]?.place ?? 0,
            'startPlayer': firstPlayerIds[playthrough.id] == playerId,
            'newPlayer': _firstPlays[(playthrough.boardGameId, playerId)] == playthrough.id,
          },
      ],
    };
  }

  /// As text, and without a point at the end of whole numbers.
  String _pointsOf(String playerId, List<Score> scores, BoardGameDetails? game) {
    final points = isCoopGame(game)
        ? null
        : scores.firstWhereOrNull((score) => score.playerId == playerId)?.score;
    return points == null
        ? ''
        : points == points.roundToDouble()
            ? points.toStringAsFixed(0)
            : '$points';
  }

  /// Otherwise the points alone would decide, which is wrong after a tiebreaker.
  bool _isWinnerSetByHand(
    BoardGameDetails? game,
    List<Score> scores,
    Map<String, PlayResult?> results,
  ) {
    if (isCoopGame(game)) {
      return true;
    }

    final points = {
      for (final score in scores)
        if (score.score != null) score.playerId: score.score!,
    };
    if (points.isEmpty) {
      return true;
    }

    final best = game?.settings?.gameFamily == GameFamily.LowestScore
        ? points.values.min
        : points.values.max;
    return results.entries.any((entry) =>
        entry.value != null && entry.value!.isWin != (points[entry.key] == best));
  }
}
