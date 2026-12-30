import 'package:collection/collection.dart';

import '../models/community/community_models.dart';
import '../models/community/game_champion.dart';
import '../models/community/shared_play.dart';
import '../models/hive/playthrough.dart';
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

/// Who has won the crown of each game in each year, and of all time by the key null. Nobody keeps
/// one on the first of January.
Map<int?, Map<String, GameChampion>> calculateChampionsByYear(Iterable<SharedPlay> plays) => {
      for (final year in <int?>{null, ...plays.map((play) => play.year)})
        year: calculateGameChampions(plays, year),
    };

/// Who wears the crown of each game in [year], or of all time without one, by [championKeyOf]. Co-op games have none.
Map<String, GameChampion> calculateGameChampions(Iterable<SharedPlay> plays, int? year) {
  final converted =
      ConvertedSharedPlays(plays.where((play) => year == null || play.year == year));
  final recordsByGameId = _recordsByGameId(converted);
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
        year: year,
        gameId: gameId,
        imageUrl: converted.boardGamesById[gameId]!.thumbnailUrl,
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

/// Every competitive game that was played in [year], or ever without one, sorted by name, with its champion or whoever
/// is the closest to the crown. [hasUnplayedGames] adds the ones that were only played before.
List<GameStanding> calculateGameStandings(
  Iterable<SharedPlay> plays,
  int? year, {
  bool hasUnplayedGames = false,
}) {
  if (year == null) {
    return _standingsIn(plays, null, const {});
  }

  final previousChampions = calculateGameChampions(plays, year - 1);
  final standings = _standingsIn(
    plays.where((play) => play.year == year),
    year,
    previousChampions,
  );
  if (!hasUnplayedGames) {
    return standings;
  }

  final names = {for (final standing in standings) championKeyOf(standing.gameName)};
  final ids = {for (final standing in standings) standing.gameId};
  return [
    ...standings,
    for (final standing
        in _standingsIn(plays.where((play) => play.year < year), year, previousChampions))
      if (!names.contains(championKeyOf(standing.gameName)) && !ids.contains(standing.gameId))
        GameStanding(
          gameId: standing.gameId,
          gameName: standing.gameName,
          imageUrl: standing.imageUrl,
          plays: 0,
          missingWins: minimumChampionPlays,
          previousChampion: standing.previousChampion,
        ),
  ].sortedBy((standing) => championKeyOf(standing.gameName));
}

List<GameStanding> _standingsIn(
  Iterable<SharedPlay> plays,
  int? year,
  Map<String, GameChampion> previousChampions,
) {
  final converted = ConvertedSharedPlays(plays);
  final playsByGameId = groupBy(converted.playthroughs, (Playthrough play) => play.boardGameId);
  return [
    for (final MapEntry(key: gameId, value: records) in _recordsByGameId(converted).entries)
      if (records.isNotEmpty)
        _createStanding(
          converted,
          year,
          previousChampions,
          gameId,
          playsByGameId[gameId]!.length,
          records.entries.sorted((entry, otherEntry) {
            final comparison =
                missingWinsOf(entry.value).compareTo(missingWinsOf(otherEntry.value));
            return comparison != 0 ? comparison : _compareRecords(entry, otherEntry);
          }).first,
        ),
  ].sortedBy((standing) => championKeyOf(standing.gameName));
}

GameStanding _createStanding(
  ConvertedSharedPlays converted,
  int? year,
  Map<String, GameChampion> previousChampions,
  String gameId,
  int plays,
  MapEntry<String, WinRecord> best,
) {
  final boardGame = converted.boardGamesById[gameId]!;
  return GameStanding(
    gameId: gameId,
    gameName: boardGame.name,
    imageUrl: boardGame.thumbnailUrl,
    plays: plays,
    best: GameChampion(
      user: CommunityUser(
        id: best.key,
        username: converted.playersById[best.key]!.name ?? '',
      ),
      gameName: boardGame.name,
      record: best.value,
      year: year,
    ),
    missingWins: missingWinsOf(best.value),
    previousChampion: previousChampions[championKeyOf(boardGame.name)],
  );
}

/// How many wins in a row it takes to wear the crown.
int missingWinsOf(WinRecord record) {
  var missingWins = 0;
  while (record.plays + missingWins < minimumChampionPlays ||
      (record.wins + missingWins) / (record.plays + missingWins) <= minimumChampionWinRate) {
    missingWins++;
  }

  return missingWins;
}

/// How often the members have won each competitive game, by its id.
Map<String, Map<String, WinRecord>> _recordsByGameId(ConvertedSharedPlays converted) {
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

  return recordsByGameId;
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
