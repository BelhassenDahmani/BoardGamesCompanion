import 'package:collection/collection.dart';

import '../models/community/community_models.dart';
import '../models/community/game_champion.dart';
import '../models/community/shared_play.dart';
import '../models/hive/score.dart';
import '../models/play_stats_filter.dart';
import '../models/player_profile_statistics.dart';
import 'player_statistics_calculator.dart';
import 'shared_plays_converter.dart';

/// Somebody who wins one play out of one isn't a champion yet.
const int minimumChampionPlays = 3;

/// The crown is for those who win more often than this.
const double minimumChampionWinRate = 0.6;

/// Games created by hand have another id on every phone, so the name tells them apart.
String championKeyOf(String gameName) => gameName.trim().toLowerCase();

/// Who wears the crown of each game, by [championKeyOf]. Co-op games have none.
Map<String, GameChampion> calculateGameChampions(Iterable<SharedPlay> plays) {
  final converted = ConvertedSharedPlays(plays);
  final scoresByPlayId = groupBy(converted.scores, (Score score) => score.playthroughId);
  final recordsByGameId = <String, Map<String, WinRecord>>{};
  for (final playthrough in converted.playthroughs) {
    final boardGame = converted.boardGamesById[playthrough.boardGameId];
    if (isCoopGame(boardGame)) {
      continue;
    }

    final records = recordsByGameId.putIfAbsent(playthrough.boardGameId, () => {});
    for (final playerId in playthrough.playerIds.where(converted.playersById.containsKey)) {
      final result = calculatePlayResult(
        playerId,
        scoresByPlayId[playthrough.id] ?? const [],
        boardGame,
      );
      if (result != null) {
        records[playerId] =
            (records[playerId] ?? const WinRecord()).add(isWin: result.isWin);
      }
    }
  }

  final champions = <String, GameChampion>{};
  for (final MapEntry(key: gameId, value: records) in recordsByGameId.entries) {
    final best = records.entries
        .where((entry) =>
            entry.value.plays >= minimumChampionPlays &&
            entry.value.winRate > minimumChampionWinRate)
        .sorted(_compareRecords)
        .firstOrNull;
    if (best != null) {
      final gameName = converted.boardGamesById[gameId]!.name;
      champions[championKeyOf(gameName)] = GameChampion(
        user: CommunityUser(
          id: best.key,
          username: converted.playersById[best.key]!.name ?? '',
        ),
        gameName: gameName,
        record: best.value,
      );
    }
  }

  // The same game may have another name, in another language for instance
  final championsById = {
    for (final MapEntry(key: gameId, value: boardGame) in converted.boardGamesById.entries)
      if (champions[championKeyOf(boardGame.name)] case final champion?) gameId: champion,
  };
  for (final play in plays) {
    if (championsById[play.gameId] case final champion?) {
      champions.putIfAbsent(championKeyOf(play.gameName), () => champion);
    }
  }

  return champions;
}

/// The best win rate first, then whoever has proven it more often.
int _compareRecords(MapEntry<String, WinRecord> entry, MapEntry<String, WinRecord> otherEntry) {
  final comparison = otherEntry.value.winRate.compareTo(entry.value.winRate);
  if (comparison != 0) {
    return comparison;
  }

  final playsComparison = otherEntry.value.plays.compareTo(entry.value.plays);
  return playsComparison != 0 ? playsComparison : entry.key.compareTo(otherEntry.key);
}
