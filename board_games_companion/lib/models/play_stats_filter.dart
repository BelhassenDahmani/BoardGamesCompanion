import 'package:flutter/material.dart' show DateTimeRange, immutable;

import '../common/enums/game_classification.dart';
import '../common/enums/game_family.dart';
import 'hive/board_game_details.dart';
import 'hive/playthrough.dart';

enum PlayStatsPeriod { allTime, last30Days, last12Months, thisYear, lastYear, custom }

enum PlayType { all, competitive, coop }

/// Narrows down which plays are taken into account by the player statistics.
@immutable
class PlayStatsFilter {
  const PlayStatsFilter({
    this.boardGameId,
    this.period = PlayStatsPeriod.allTime,
    this.customPeriod,
    this.playType = PlayType.all,
    this.numberOfPlayers,
  });

  /// A filter for the plays that started between the two days, both included.
  PlayStatsFilter.between(DateTime start, DateTime end)
      : this(
          period: PlayStatsPeriod.custom,
          customPeriod: DateTimeRange(start: start, end: end),
        );

  /// Plays with this many players or more are filtered together.
  static const int maxNumberOfPlayers = 5;

  final String? boardGameId;
  final PlayStatsPeriod period;

  /// First and last day, both included. Used only when [period] is [PlayStatsPeriod.custom].
  final DateTimeRange? customPeriod;
  final PlayType playType;
  final int? numberOfPlayers;

  bool get isActive =>
      boardGameId != null ||
      period != PlayStatsPeriod.allTime ||
      playType != PlayType.all ||
      numberOfPlayers != null;

  PlayStatsFilter withBoardGameId(String? boardGameId) => PlayStatsFilter(
        boardGameId: boardGameId,
        period: period,
        customPeriod: customPeriod,
        playType: playType,
        numberOfPlayers: numberOfPlayers,
      );

  PlayStatsFilter withPeriod(PlayStatsPeriod period, {DateTimeRange? customPeriod}) =>
      PlayStatsFilter(
        boardGameId: boardGameId,
        period: period,
        customPeriod: customPeriod,
        playType: playType,
        numberOfPlayers: numberOfPlayers,
      );

  PlayStatsFilter withPlayType(PlayType playType) => PlayStatsFilter(
        boardGameId: boardGameId,
        period: period,
        customPeriod: customPeriod,
        playType: playType,
        numberOfPlayers: numberOfPlayers,
      );

  PlayStatsFilter withNumberOfPlayers(int? numberOfPlayers) => PlayStatsFilter(
        boardGameId: boardGameId,
        period: period,
        customPeriod: customPeriod,
        playType: playType,
        numberOfPlayers: numberOfPlayers,
      );

  bool matches(Playthrough playthrough, BoardGameDetails? boardGame, DateTime now) {
    if (boardGameId != null && playthrough.boardGameId != boardGameId) {
      return false;
    }

    if (numberOfPlayers != null) {
      final players = playthrough.playerIds.length;
      final matchesNumberOfPlayers = numberOfPlayers! >= maxNumberOfPlayers
          ? players >= maxNumberOfPlayers
          : players == numberOfPlayers;
      if (!matchesNumberOfPlayers) {
        return false;
      }
    }

    if (playType != PlayType.all && (playType == PlayType.coop) != isCoopGame(boardGame)) {
      return false;
    }

    final startDate = playthrough.startDate.toLocal();
    return switch (period) {
      PlayStatsPeriod.allTime => true,
      PlayStatsPeriod.last30Days =>
        !startDate.isBefore(DateTime(now.year, now.month, now.day - 30)),
      PlayStatsPeriod.last12Months =>
        !startDate.isBefore(DateTime(now.year - 1, now.month, now.day)),
      PlayStatsPeriod.thisYear => startDate.year == now.year,
      PlayStatsPeriod.lastYear => startDate.year == now.year - 1,
      PlayStatsPeriod.custom => customPeriod == null ||
          (!startDate.isBefore(customPeriod!.start) &&
              startDate.isBefore(DateTime(
                customPeriod!.end.year,
                customPeriod!.end.month,
                customPeriod!.end.day + 1,
              ))),
    };
  }
}

bool isCoopGame(BoardGameDetails? boardGame) =>
    boardGame?.settings?.gameFamily == GameFamily.Cooperative ||
    boardGame?.settings?.gameClassification == GameClassification.NoScore;
