import 'package:collection/collection.dart';

import '../extensions/string_extensions.dart';
import '../models/community/shared_play.dart';
import '../models/hive/board_game_details.dart';
import '../models/hive/playthrough.dart';
import 'shared_plays_converter.dart';

/// The plays with the user that only other members have recorded, newest first.
///
/// What the user has already noted themselves is left out: the same day, game and number of
/// players. So are the [importedIds], also when the user has deleted them since.
List<SharedPlay> findPlaysToImport({
  required Iterable<SharedPlay> plays,
  required String userId,
  required Set<String> importedIds,
  required Set<String> importedPlaythroughIds,
  required Iterable<Playthrough> playthroughs,
  required Map<String, BoardGameDetails> boardGamesById,
  required Map<String, String> replacedGames,
}) {
  final myKeys = {
    for (final play in plays)
      if (play.recorderId == userId || importedIds.contains(play.id)) sharedPlayKeyOf(play),
  };
  final candidates = withoutDuplicates(plays)
      .where((play) =>
          play.recorderId != userId &&
          play.players.any((player) => player.user?.id == userId) &&
          !myKeys.contains(sharedPlayKeyOf(play)))
      .toList();
  if (candidates.isEmpty) {
    return const [];
  }

  // These are the same as a play of somebody else, which isn't a candidate any more
  final othersKeys = {
    for (final play in plays)
      if (play.recorderId != userId) sharedPlayKeyOf(play),
  };
  final settledIds = {
    ...importedPlaythroughIds,
    for (final play in plays)
      if (play.recorderId == userId && othersKeys.contains(sharedPlayKeyOf(play))) play.playId,
  };
  String dayOf(DateTime date) => '${date.year}-${date.month}-${date.day}';
  final myPlays = groupBy(
    playthroughs.where((playthrough) => !settledIds.contains(playthrough.id)),
    (Playthrough playthrough) =>
        '${dayOf(playthrough.startDate.toLocal())}|${playthrough.playerIds.length}',
  );
  final missingPlays = <SharedPlay>[];
  for (final play in candidates) {
    final sameEvening =
        myPlays['${dayOf(play.playedAt.toLocal())}|${play.players.length}'] ?? <Playthrough>[];
    final mine = sameEvening.firstWhereOrNull((playthrough) =>
        playthrough.boardGameId == play.gameId ||
        playthrough.boardGameId == replacedGames[play.gameId] ||
        normalizeName(boardGamesById[playthrough.boardGameId]?.name ?? '') ==
            normalizeName(play.gameName));
    if (mine == null) {
      missingPlays.add(play);
    } else {
      // The same game may have been played twice that day
      sameEvening.remove(mine);
    }
  }

  return missingPlays.sorted((play, other) => other.playedAt.compareTo(play.playedAt));
}
