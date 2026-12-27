import 'dart:math';

import 'package:collection/collection.dart';

import '../common/enums/game_family.dart';
import '../models/hive/board_game_details.dart';
import '../models/hive/no_score_game_result.dart';
import '../models/hive/player.dart';
import '../models/hive/playthrough.dart';
import '../models/hive/score.dart';
import '../models/play_stats_filter.dart';
import '../models/player_profile_statistics.dart';

/// Minimum number of shared competitive plays before someone can be called a rival or a nemesis.
const int minimumPlaysForRivalry = 3;

const int _numberOfMonths = 12;

/// Calculates all-time statistics of a player from the [finishedPlaythroughs] they took part in.
///
/// Returns null when the player hasn't finished any game.
PlayerProfileStatistics? calculatePlayerProfileStatistics({
  required String playerId,
  required Iterable<Playthrough> finishedPlaythroughs,
  required Iterable<Score> scores,
  required Map<String, BoardGameDetails> boardGamesById,
  required Map<String, Player> playersById,
  required DateTime now,
  Map<String, String> firstPlayerIds = const {},
}) {
  final playthroughs =
      finishedPlaythroughs.where((playthrough) => playthrough.playerIds.contains(playerId)).toList();
  if (playthroughs.isEmpty) {
    return null;
  }

  final playthroughIds = playthroughs.map((playthrough) => playthrough.id).toSet();
  final scoresByPlaythroughId = groupBy(
    scores.where((score) => playthroughIds.contains(score.playthroughId)),
    (Score score) => score.playthroughId!,
  );

  var playtime = Duration.zero;
  var competitiveRecord = const WinRecord();
  var coopRecord = const WinRecord();
  var startingRecord = const WinRecord();
  final playsByGameId = <String, int>{};
  final playtimeByGameId = <String, Duration>{};
  final recordByGameId = <String, WinRecord>{};
  final pointsByGameId = <String, List<double>>{};
  final headToHeadTallies = <String, _HeadToHeadTally>{};

  for (final playthrough in playthroughs) {
    final boardGameId = playthrough.boardGameId;
    final playthroughPlaytime =
        (playthrough.endDate ?? playthrough.startDate).difference(playthrough.startDate);
    playtime += playthroughPlaytime;
    playtimeByGameId[boardGameId] =
        (playtimeByGameId[boardGameId] ?? Duration.zero) + playthroughPlaytime;
    playsByGameId.update(boardGameId, (plays) => plays + 1, ifAbsent: () => 1);

    for (final opponentId in playthrough.playerIds.toSet()) {
      if (opponentId != playerId) {
        headToHeadTallies.putIfAbsent(opponentId, () => _HeadToHeadTally()).sharedPlays++;
      }
    }

    final playthroughScores = scoresByPlaythroughId[playthrough.id] ?? <Score>[];
    final playerScore = playthroughScores.firstWhereOrNull((score) => score.playerId == playerId);
    if (playerScore == null) {
      continue;
    }

    final boardGame = boardGamesById[boardGameId];
    if (!isCoopGame(boardGame) && playerScore.hasNumericalScore) {
      pointsByGameId.putIfAbsent(boardGameId, () => []).add(playerScore.score!);
    }

    final result = calculatePlayResult(playerId, playthroughScores, boardGame);
    if (result == null) {
      continue;
    }

    recordByGameId[boardGameId] =
        (recordByGameId[boardGameId] ?? const WinRecord()).add(isWin: result.isWin);
    if (result.isCoop) {
      coopRecord = coopRecord.add(isWin: result.isWin);
      continue;
    }

    competitiveRecord = competitiveRecord.add(isWin: result.isWin);
    if (firstPlayerIds[playthrough.id] == playerId) {
      startingRecord = startingRecord.add(isWin: result.isWin);
    }
    for (final opponentScore in _rankedOpponentScores(playerId, playthroughScores)) {
      final tally = headToHeadTallies.putIfAbsent(opponentScore.playerId, () => _HeadToHeadTally());
      final comparison = _comparePlacement(playerScore, opponentScore, _gameFamilyOf(boardGame));
      if (comparison < 0) {
        tally.wins++;
      } else if (comparison > 0) {
        tally.losses++;
      } else {
        tally.ties++;
      }
    }
  }

  final headToHeadRecords = headToHeadTallies.entries
      .where((entry) => playersById.containsKey(entry.key))
      .map((entry) => entry.value.toRecord(playersById[entry.key]!))
      .toList()
    ..sort((record, otherRecord) => _compareDescendingThenByName(
          record,
          otherRecord,
          (r) => r.sharedPlays,
        ));

  final games = playsByGameId.entries
      .where((entry) => boardGamesById.containsKey(entry.key))
      .map((entry) => PlayerGameStatistics(
            boardGame: boardGamesById[entry.key]!,
            totalPlays: entry.value,
            totalPlaytimeInSeconds: playtimeByGameId[entry.key]!.inSeconds,
            record: recordByGameId[entry.key] ?? const WinRecord(),
            bestScore: pointsByGameId[entry.key]?.reduce(
              _gameFamilyOf(boardGamesById[entry.key]) == GameFamily.LowestScore
                  ? min<double>
                  : max<double>,
            ),
            averageScore: pointsByGameId[entry.key]?.average,
            lastTimePlayed: finishedPlaythroughs
                .where((playthrough) =>
                    playthrough.boardGameId == entry.key &&
                    playthrough.playerIds.contains(playerId))
                .map((playthrough) => playthrough.startDate)
                .maxOrNull,
          ))
      .toList()
    ..sort((game, otherGame) {
      final playsComparison = otherGame.totalPlays.compareTo(game.totalPlays);
      return playsComparison != 0
          ? playsComparison
          : game.boardGame.name.compareTo(otherGame.boardGame.name);
    });

  final startDates = playthroughs.map((playthrough) => playthrough.startDate.toLocal()).toList();

  return PlayerProfileStatistics(
    totalPlays: playthroughs.length,
    totalPlaytimeInSeconds: playtime.inSeconds,
    differentGamesPlayed: playsByGameId.length,
    lastTimePlayed: playthroughs
        .map((playthrough) => playthrough.startDate)
        .reduce((date, otherDate) => date.isAfter(otherDate) ? date : otherDate),
    competitiveRecord: competitiveRecord,
    coopRecord: coopRecord,
    startingRecord: startingRecord,
    games: games,
    headToHeadRecords: headToHeadRecords,
    playsPerMonth: _playsPerMonth(startDates, now),
    playsPerYear: _playsPerYear(startDates),
    rival: _topRecord(headToHeadRecords, (record) => record.wins),
    nemesis: _topRecord(headToHeadRecords, (record) => record.losses),
    buddy: headToHeadRecords.firstOrNull,
  );
}

/// Returns null when the result wasn't recorded or there was nobody to play against.
PlayResult? calculatePlayResult(
  String playerId,
  Iterable<Score> playthroughScores,
  BoardGameDetails? boardGame,
) {
  final playerScore = playthroughScores.firstWhereOrNull((score) => score.playerId == playerId);
  if (playerScore == null) {
    return null;
  }

  if (isCoopGame(boardGame)) {
    final coopResult = playerScore.noScoreGameResult?.cooperativeGameResult;
    return coopResult == null
        ? null
        : PlayResult(isCoop: true, isWin: coopResult == CooperativeGameResult.win);
  }

  final opponentScores = _rankedOpponentScores(playerId, playthroughScores);
  if (!_isRanked(playerScore) || opponentScores.isEmpty) {
    return null;
  }

  final gameFamily = _gameFamilyOf(boardGame);
  final playersAbove = opponentScores
      .where((opponentScore) => _comparePlacement(playerScore, opponentScore, gameFamily) > 0)
      .length;
  return PlayResult(
    isCoop: false,
    isWin: playersAbove == 0,
    place: playersAbove + 1,
    numberOfRankedPlayers: opponentScores.length + 1,
  );
}

/// Players without a value for the [metric], or with less than [minimumPlays] plays that count
/// towards it, are left out.
///
/// Scores can only be compared within a single game, so [RankingMetric.bestScore] and
/// [RankingMetric.averageScore] need plays of one game only.
List<PlayerRanking> rankPlayers({
  required Map<Player, PlayerProfileStatistics> statisticsByPlayer,
  required RankingMetric metric,
  int minimumPlays = 1,
}) {
  final values = <({Player player, PlayerProfileStatistics statistics, num value})>[];
  // Co-op outcomes belong to the table, so win rates are based on them only if there is nothing else.
  final isCompetitive =
      statisticsByPlayer.values.any((statistics) => statistics.competitiveRecord.hasPlays);
  var isLowestFirst = false;
  for (final entry in statisticsByPlayer.entries) {
    final statistics = entry.value;
    final game = statistics.games.length == 1 ? statistics.games.single : null;
    final record = isCompetitive ? statistics.competitiveRecord : statistics.coopRecord;
    final num? value = switch (metric) {
      RankingMetric.wins => statistics.totalWins,
      RankingMetric.winRate =>
        record.hasPlays && record.plays >= minimumPlays ? record.winRate : null,
      RankingMetric.plays => statistics.totalPlays,
      RankingMetric.differentGames => statistics.differentGamesPlayed,
      RankingMetric.playtime => statistics.totalPlaytimeInSeconds,
      RankingMetric.bestScore => game?.bestScore,
      RankingMetric.averageScore =>
        statistics.totalPlays >= minimumPlays ? game?.averageScore : null,
    };
    if (value == null) {
      continue;
    }

    if (metric == RankingMetric.bestScore || metric == RankingMetric.averageScore) {
      isLowestFirst = _gameFamilyOf(game?.boardGame) == GameFamily.LowestScore;
    }
    values.add((player: entry.key, statistics: statistics, value: value));
  }

  values.sort((entry, otherEntry) {
    final comparison = isLowestFirst
        ? entry.value.compareTo(otherEntry.value)
        : otherEntry.value.compareTo(entry.value);
    if (comparison != 0) {
      return comparison;
    }

    final playsComparison =
        otherEntry.statistics.totalPlays.compareTo(entry.statistics.totalPlays);
    return playsComparison != 0
        ? playsComparison
        : (entry.player.name ?? '').compareTo(otherEntry.player.name ?? '');
  });

  final rankings = <PlayerRanking>[];
  for (var index = 0; index < values.length; index++) {
    final entry = values[index];
    final isTied = index > 0 && values[index - 1].value == entry.value;
    rankings.add(PlayerRanking(
      rank: isTied ? rankings.last.rank : index + 1,
      player: entry.player,
      statistics: entry.statistics,
      value: entry.value,
    ));
  }

  return rankings;
}

/// Plays imported from BGG may have a winner but no points.
bool _isRanked(Score score) => score.hasNumericalScore || score.scoreGameResult?.place != null;

GameFamily _gameFamilyOf(BoardGameDetails? boardGame) =>
    boardGame?.settings?.gameFamily ?? GameFamily.HighestScore;

List<Score> _rankedOpponentScores(String playerId, Iterable<Score> playthroughScores) =>
    playthroughScores
        .where((score) => score.playerId != playerId && _isRanked(score))
        .toList();

/// Negative when [score] finished above [otherScore], positive when below and zero for a tie.
///
/// Plays imported from BGG or recorded a long time ago have points but no place.
int _comparePlacement(Score score, Score otherScore, GameFamily gameFamily) {
  final place = score.scoreGameResult?.place;
  final otherPlace = otherScore.scoreGameResult?.place;
  if (place != null && otherPlace != null) {
    return place.compareTo(otherPlace);
  }

  if (score.score == null || otherScore.score == null) {
    return 0;
  }

  return gameFamily == GameFamily.LowestScore
      ? score.score!.compareTo(otherScore.score!)
      : otherScore.score!.compareTo(score.score!);
}

HeadToHeadRecord? _topRecord(
  List<HeadToHeadRecord> records,
  int Function(HeadToHeadRecord record) count,
) {
  final candidates = records
      .where((record) => record.competitivePlays >= minimumPlaysForRivalry && count(record) > 0)
      .toList()
    ..sort((record, otherRecord) => _compareDescendingThenByName(record, otherRecord, count));

  return candidates.firstOrNull;
}

int _compareDescendingThenByName(
  HeadToHeadRecord record,
  HeadToHeadRecord otherRecord,
  int Function(HeadToHeadRecord record) count,
) {
  final comparison = count(otherRecord).compareTo(count(record));
  return comparison != 0
      ? comparison
      : (record.opponent.name ?? '').compareTo(otherRecord.opponent.name ?? '');
}

List<PeriodPlays> _playsPerMonth(List<DateTime> startDates, DateTime now) => [
      for (var monthsAgo = _numberOfMonths - 1; monthsAgo >= 0; monthsAgo--)
        () {
          final month = DateTime(now.year, now.month - monthsAgo);
          return PeriodPlays(
            start: month,
            plays: startDates
                .where((date) => date.year == month.year && date.month == month.month)
                .length,
          );
        }(),
    ];

List<PeriodPlays> _playsPerYear(List<DateTime> startDates) {
  final datesByYear = groupBy(startDates, (DateTime date) => date.year);
  final years = datesByYear.keys.toList()..sort((year, otherYear) => otherYear.compareTo(year));
  return [
    for (final year in years) PeriodPlays(start: DateTime(year), plays: datesByYear[year]!.length),
  ];
}

class _HeadToHeadTally {
  int wins = 0;
  int losses = 0;
  int ties = 0;
  int sharedPlays = 0;

  HeadToHeadRecord toRecord(Player opponent) => HeadToHeadRecord(
        opponent: opponent,
        wins: wins,
        losses: losses,
        ties: ties,
        sharedPlays: sharedPlays,
      );
}
