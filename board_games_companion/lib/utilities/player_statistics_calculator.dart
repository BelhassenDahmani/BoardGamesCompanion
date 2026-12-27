import 'package:collection/collection.dart';

import '../common/enums/game_classification.dart';
import '../common/enums/game_family.dart';
import '../models/hive/board_game_details.dart';
import '../models/hive/no_score_game_result.dart';
import '../models/hive/player.dart';
import '../models/hive/playthrough.dart';
import '../models/hive/score.dart';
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
  final playsByGameId = <String, int>{};
  final recordByGameId = <String, WinRecord>{};
  final headToHeadTallies = <String, _HeadToHeadTally>{};

  for (final playthrough in playthroughs) {
    final boardGameId = playthrough.boardGameId;
    playtime += (playthrough.endDate ?? playthrough.startDate).difference(playthrough.startDate);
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

    final settings = boardGamesById[boardGameId]?.settings;
    final gameFamily = settings?.gameFamily ?? GameFamily.HighestScore;
    final isCoopPlay = gameFamily == GameFamily.Cooperative ||
        settings?.gameClassification == GameClassification.NoScore;

    final bool isWin;
    if (isCoopPlay) {
      final result = playerScore.noScoreGameResult?.cooperativeGameResult;
      if (result == null) {
        continue;
      }

      isWin = result == CooperativeGameResult.win;
      coopRecord = coopRecord.add(isWin: isWin);
    } else {
      final opponentScores = playthroughScores
          .where((score) => score.playerId != playerId && score.hasNumericalScore)
          .toList();
      // There is nobody to win against in a solo play.
      if (!playerScore.hasNumericalScore || opponentScores.isEmpty) {
        continue;
      }

      var isBeaten = false;
      for (final opponentScore in opponentScores) {
        final tally =
            headToHeadTallies.putIfAbsent(opponentScore.playerId, () => _HeadToHeadTally());
        final comparison = _comparePlacement(playerScore, opponentScore, gameFamily);
        if (comparison < 0) {
          tally.wins++;
        } else if (comparison > 0) {
          tally.losses++;
          isBeaten = true;
        } else {
          tally.ties++;
        }
      }

      isWin = !isBeaten;
      competitiveRecord = competitiveRecord.add(isWin: isWin);
    }

    recordByGameId[boardGameId] =
        (recordByGameId[boardGameId] ?? const WinRecord()).add(isWin: isWin);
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
            record: recordByGameId[entry.key] ?? const WinRecord(),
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
    games: games,
    headToHeadRecords: headToHeadRecords,
    playsPerMonth: _playsPerMonth(startDates, now),
    playsPerYear: _playsPerYear(startDates),
    rival: _topRecord(headToHeadRecords, (record) => record.wins),
    nemesis: _topRecord(headToHeadRecords, (record) => record.losses),
    buddy: headToHeadRecords.firstOrNull,
  );
}

/// Negative when [score] finished above [otherScore], positive when below and zero for a tie.
///
/// Plays imported from BGG or recorded a long time ago have points but no place.
int _comparePlacement(Score score, Score otherScore, GameFamily gameFamily) {
  final place = score.scoreGameResult?.place;
  final otherPlace = otherScore.scoreGameResult?.place;
  if (place != null && otherPlace != null) {
    return place.compareTo(otherPlace);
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
