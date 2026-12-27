import 'package:flutter/foundation.dart';

import '../models/bgg/bgg_play_record.dart';
import '../models/hive/player.dart';
import '../models/hive/playthrough.dart';
import 'bgg_play_converter.dart';

/// What importing the plays of a BGG user would do. Nothing is changed until it's applied.
@immutable
class BggImportPlan {
  const BggImportPlan({
    required this.total,
    required this.alreadyImported,
    required this.duplicates,
    required this.possibleDuplicates,
    required this.newPlays,
    required this.elsewherePlays,
  });

  final int total;

  /// Imported before.
  final int alreadyImported;

  /// Recorded in the app on the same day, with the same game and the same number of players.
  final int duplicates;

  /// Almost the same as a play recorded in the app, so the user has to decide.
  final List<BggPlayRecord> possibleDuplicates;

  /// Plays of the user that are missing in the app.
  final List<BggPlayRecord> newPlays;

  /// Plays of a friend that the user didn't take part in.
  final List<BggPlayRecord> elsewherePlays;
}

/// [me] is the user of the app, [owner] is the player whose BGG account the [records] come from.
BggImportPlan planBggImport({
  required List<BggPlayRecord> records,
  required Player owner,
  required Player me,
  required Iterable<Playthrough> playthroughs,
  Map<String, List<String>> expansionIds = const {},
  String? Function(String boardGameId)? baseGameIdOf,
}) {
  final importedIds = playthroughs.map((playthrough) => playthrough.bggPlayId).nonNulls.toSet();
  // Every recorded play can match only one play from BGG
  final candidates = playthroughs
      .where((playthrough) =>
          playthrough.bggPlayId == null &&
          playthrough.playerIds.contains(me.id) &&
          playthrough.playerIds.contains(owner.id))
      .toList();

  final myRecords = <BggPlayRecord>[];
  final elsewherePlays = <BggPlayRecord>[];
  for (final record in records) {
    final isMine = owner.id == me.id || record.players.any((player) => isSamePlayer(me, player));
    (isMine ? myRecords : elsewherePlays).add(record);
  }

  final toMatch = myRecords.where((record) => !importedIds.contains(record.id)).toList();
  // Exact matches go first, so that they aren't taken by the similar ones
  final unmatched = <BggPlayRecord>[];
  for (final record in toMatch) {
    final matches = candidates
        .where((playthrough) => _isSamePlay(record, owner, playthrough, expansionIds))
        .take(record.quantity)
        .toList();
    if (matches.isEmpty) {
      unmatched.add(record);
    } else {
      matches.forEach(candidates.remove);
    }
  }

  final possibleDuplicates = <BggPlayRecord>[];
  final newPlays = <BggPlayRecord>[];
  for (final record in unmatched) {
    final baseGameId = baseGameIdOf?.call(record.boardGameId);
    final index = candidates.indexWhere(
      (playthrough) => _isSimilarPlay(record, playthrough, expansionIds, baseGameId),
    );
    if (index == -1) {
      // Some log the same evening twice, once on the base game and once on the expansion
      final isLoggedOnBaseGame = baseGameId != null &&
          myRecords.any((other) => other.boardGameId == baseGameId && other.date == record.date);
      (isLoggedOnBaseGame ? possibleDuplicates : newPlays).add(record);
    } else {
      candidates.removeAt(index);
      possibleDuplicates.add(record);
    }
  }

  return BggImportPlan(
    total: records.length,
    alreadyImported: myRecords.length - toMatch.length,
    duplicates: toMatch.length - unmatched.length,
    possibleDuplicates: possibleDuplicates,
    newPlays: newPlays,
    elsewherePlays: elsewherePlays,
  );
}

/// Plays recorded in the app that [me] hasn't logged on BGG, most recent first.
List<Playthrough> findPlaysMissingOnBgg({
  required List<BggPlayRecord> records,
  required Player me,
  required Iterable<Playthrough> playthroughs,
  Map<String, List<String>> expansionIds = const {},
  String? Function(String boardGameId)? baseGameIdOf,
}) {
  final recordIds = records.map((record) => record.id).toSet();
  final remainingRecords = [
    for (final record in records)
      for (var i = 0; i < record.quantity; i++) record,
  ];

  final missing = <Playthrough>[];
  for (final playthrough in playthroughs) {
    if (!playthrough.playerIds.contains(me.id) || recordIds.contains(playthrough.bggPlayId)) {
      continue;
    }

    final index = remainingRecords.indexWhere((record) =>
        _isSamePlay(record, me, playthrough, expansionIds) ||
        _isSimilarPlay(
          record,
          playthrough,
          expansionIds,
          baseGameIdOf?.call(record.boardGameId),
        ));
    if (index == -1) {
      missing.add(playthrough);
    } else {
      remainingRecords.removeAt(index);
    }
  }

  return missing..sort((play, otherPlay) => otherPlay.startDate.compareTo(play.startDate));
}

bool _isSamePlay(
  BggPlayRecord record,
  Player owner,
  Playthrough playthrough,
  Map<String, List<String>> expansionIds,
) =>
    _isSameGame(record, playthrough, expansionIds) &&
    _daysApart(record, playthrough) == 0 &&
    // The number of players says nothing when no players were logged
    (record.players.isEmpty ||
        recordPlayersWithOwner(record, owner).length == playthrough.playerIds.length);

bool _isSimilarPlay(
  BggPlayRecord record,
  Playthrough playthrough,
  Map<String, List<String>> expansionIds,
  String? baseGameId,
) =>
    (_isSameGame(record, playthrough, expansionIds) || playthrough.boardGameId == baseGameId) &&
    _daysApart(record, playthrough) <= 1;

/// On BGG the same play might be logged on the expansion.
bool _isSameGame(
  BggPlayRecord record,
  Playthrough playthrough,
  Map<String, List<String>> expansionIds,
) =>
    record.boardGameId == playthrough.boardGameId ||
    (expansionIds[playthrough.id]?.contains(record.boardGameId) ?? false);

int _daysApart(BggPlayRecord record, Playthrough playthrough) {
  final date = playthrough.startDate.toLocal();
  return DateTime.utc(date.year, date.month, date.day)
      .difference(DateTime.utc(record.date.year, record.date.month, record.date.day))
      .inDays
      .abs();
}
