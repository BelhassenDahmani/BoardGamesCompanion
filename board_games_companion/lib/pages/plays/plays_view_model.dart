// ignore_for_file: library_private_types_in_public_api

import 'package:basics/basics.dart';
import 'package:board_games_companion/common/enums/plays_stats_preset_time_period.dart';
import 'package:board_games_companion/common/helpers/date_time_helpers.dart';
import 'package:board_games_companion/extensions/playthroughs_extensions.dart';
import 'package:board_games_companion/pages/plays/historical_playthrough.dart';
import 'package:board_games_companion/pages/plays/most_played_game.dart';
import 'package:board_games_companion/pages/plays/plays_stats_visual_states.dart';
import 'package:board_games_companion/pages/plays/time_period.dart';
import 'package:clock/clock.dart';
import 'package:collection/collection.dart';
import 'package:flutter/material.dart';
import 'package:injectable/injectable.dart';
import 'package:mobx/mobx.dart';
import 'package:tuple/tuple.dart';

import '../../common/enums/plays_tab.dart';
import '../../extensions/date_time_extensions.dart';
import '../../models/hive/board_game_details.dart';
import '../../models/hive/player.dart';
import '../../models/hive/playthrough.dart';
import '../../models/hive/score.dart';
import '../../models/player_score.dart';
import '../../models/playthroughs/playthrough_details.dart';
import '../../services/analytics_service.dart';
import '../../stores/board_games_store.dart';
import '../../stores/players_store.dart';
import '../../stores/playthroughs_store.dart';
import '../../stores/scores_store.dart';
import '../../utilities/players_sorting.dart';
import 'board_game_playthrough.dart';

part 'plays_view_model.g.dart';

@injectable
class PlaysViewModel = _PlaysViewModel with _$PlaysViewModel;

abstract class _PlaysViewModel with Store {
  _PlaysViewModel(
    this._playthroughsStore,
    this._boardGamesStore,
    this._playersStore,
    this._scoreStore,
    this._analyticsService,
  );

  static const Map<int, Tuple2<String, String>> _screenViewByTabIndex = {
    0: Tuple2<String, String>('History', 'PlaysHistoryPage'),
    1: Tuple2<String, String>('Statistics', 'PlaysStatisticsPage'),
  };

  Duration get _endOfday => const Duration(
        hours: Duration.hoursPerDay - 1,
        minutes: Duration.minutesPerHour - 1,
        seconds: Duration.secondsPerMinute - 1,
      );

  final PlaythroughsStore _playthroughsStore;
  final BoardGamesStore _boardGamesStore;
  final PlayersStore _playersStore;
  final ScoresStore _scoreStore;
  final AnalyticsService _analyticsService;

  @observable
  ObservableFuture<void>? futureLoadData;

  @observable
  PlaysTab selectedTab = PlaysTab.history;

  @computed
  Map<String, Score> get _scores => {
        for (final Score score
            in _scoreStore.scores.where((Score score) => score.playthroughId.isNotNullOrBlank))
          score.toMapKey(): score
      };

  @computed
  List<Playthrough> get finishedPlaythroughs => _playthroughsStore.finishedPlaythroughs.toList();

  @computed
  List<HistoricalPlaythrough> get historicalPlaythroughs {
    final result = <HistoricalPlaythrough>[];
    final playthroughsGrouped = groupBy(finishedPlaythroughs.sortedByStartDate,
        (Playthrough playthrough) => historicalPlaythroughDateFormat.format(playthrough.startDate));

    for (final playthroughsEntry in playthroughsGrouped.entries) {
      result.add(
        HistoricalPlaythrough.withDateHeader(
          playedOn: historicalPlaythroughDateFormat.parse(playthroughsEntry.key),
          boardGamePlaythroughs: _mapToBoardGamePlaythrough(playthroughsEntry.value.first),
        ),
      );

      if (playthroughsEntry.value.length <= 1) {
        continue;
      }

      for (final playthrough in playthroughsEntry.value.skip(1)) {
        result.add(HistoricalPlaythrough.withoutDateHeader(
          boardGamePlaythroughs: _mapToBoardGamePlaythrough(playthrough),
        ));
      }
    }

    return result;
  }

  List<BoardGamePlaythrough> get plays =>
      historicalPlaythroughs.map((play) => play.boardGamePlaythroughs).toList();

  List<BoardGameDetails> get playedGames {
    final gameIds = finishedPlaythroughs.map((playthrough) => playthrough.boardGameId).toSet();
    return gameIds.map((id) => _boardGamesStore.allBoardGamesMap[id]).nonNulls.toList()
      ..sort((game, otherGame) => game.name.toLowerCase().compareTo(otherGame.name.toLowerCase()));
  }

  /// Everyone who has played anything, most plays first.
  List<Player> get playersWithPlays {
    final playerIds = finishedPlaythroughs.expand((playthrough) => playthrough.playerIds).toSet();
    return sortPlayers(
      playerIds.map((id) => _playersStore.playersById[id]).nonNulls.toList(),
      PlayersSort.mostPlayed,
      finishedPlaythroughs,
    );
  }

  int? get firstYear =>
      finishedPlaythroughs.map((playthrough) => playthrough.startDate.year).minOrNull;

  @computed
  bool get hasAnyFinishedPlaythroughs => finishedPlaythroughs.isNotEmpty;

  @observable
  PlaysStatsVisualState playsStatsVisualState = const PlaysStatsVisualState.init();

  @action
  void loadData() => futureLoadData = ObservableFuture<void>(_loadData());

  @action
  void setSelectTab(PlaysTab selectedTab) {
    this.selectedTab = selectedTab;
    if (selectedTab == PlaysTab.statistics) {
      // Going through the tabs shouldn't reset the period picked by the user
      _reloadStats();
    }
  }

  @action
  Future<void> updatePlaysPresetTimePeriod(PlayStatsPresetTimePeriod? presetTimePeriod) async {
    if (presetTimePeriod == null) {
      return;
    }

    _statsTimePeriod = presetTimePeriod;
    final showStatsTimePeriod = _calculatePresetTimePeriod(presetTimePeriod);
    await _loadStats(showStatsTimePeriod.from, showStatsTimePeriod.to, presetTimePeriod);
  }

  @action
  Future<void> updatePlaysCustomTimePeriod(DateTimeRange dateTimeRange) async {
    _statsTimePeriod = PlayStatsPresetTimePeriod.Custom;
    _customStatsTimePeriod = dateTimeRange;
    await _loadStats(
      dateTimeRange.start,
      dateTimeRange.end.add(_endOfday),
      PlayStatsPresetTimePeriod.Custom,
    );
  }

  PlayStatsPresetTimePeriod _statsTimePeriod = PlayStatsPresetTimePeriod.AllTime;
  DateTimeRange? _customStatsTimePeriod;

  Future<void> _reloadStats() => _statsTimePeriod == PlayStatsPresetTimePeriod.Custom
      ? updatePlaysCustomTimePeriod(_customStatsTimePeriod!)
      : updatePlaysPresetTimePeriod(_statsTimePeriod);

  Future<void> trackTabChange(int tabIndex) async {
    await _analyticsService.logScreenView(
      screenName: _screenViewByTabIndex[tabIndex]!.item1,
      screenClass: _screenViewByTabIndex[tabIndex]!.item2,
    );
  }

  Future<void> _loadData() async {
    await _scoreStore.loadScores();
    await _playersStore.loadPlayers();
    await _playthroughsStore.loadPlaythroughs();
  }

  Future<void> _loadStats(
    DateTime timePeriodFrom,
    DateTime timePeriodTo,
    PlayStatsPresetTimePeriod presetTimePeriod,
  ) async {
    playsStatsVisualState = const PlaysStatsVisualState.loading();
    if (historicalPlaythroughs.isEmpty) {
      playsStatsVisualState = const PlaysStatsVisualState.empty();
      return;
    }

    final boardGamePlaythroughsInPeriod = historicalPlaythroughs
        .where((hp) =>
            hp.boardGamePlaythroughs.playthrough.endDate! >= timePeriodFrom &&
            hp.boardGamePlaythroughs.playthrough.endDate! <= timePeriodTo)
        .map((hp) => hp.boardGamePlaythroughs)
        .toList();
    if (boardGamePlaythroughsInPeriod.isEmpty) {
      playsStatsVisualState = PlaysStatsVisualState.noStatsInPeriod(
        timePeriod: TimePeriod(
          presetTimePeriod: presetTimePeriod,
          earliestPlaythrough:
              historicalPlaythroughs.last.boardGamePlaythroughs.playthrough.endDate!,
          from: timePeriodFrom,
          to: timePeriodTo,
        ),
      );
      return;
    }

    final playthroughsGroupedByGame = groupBy(
        boardGamePlaythroughsInPeriod, (BoardGamePlaythrough bgp) => bgp.boardGameDetails.id);
    final mostPlayedGames = <MostPlayedGame>[];
    for (final playthroughsGrouped in playthroughsGroupedByGame.entries) {
      final boardGameDetails =
          _boardGamesStore.allBoardGamesInCollectionsMap[playthroughsGrouped.key];
      if (boardGameDetails == null) {
        continue;
      }

      mostPlayedGames.add(MostPlayedGame(
        boardGameDetails: boardGameDetails,
        totalNumberOfPlays: playthroughsGrouped.value.length,
        totalTimePlayedInSeconds: playthroughsGrouped.value
            .map((e) => e.playthrough.duration.inSeconds)
            .reduce((a, b) => a + b),
      ));
    }

    playsStatsVisualState = PlaysStatsVisualState.stats(
      timePeriod: TimePeriod(
        presetTimePeriod: presetTimePeriod,
        earliestPlaythrough: historicalPlaythroughs.last.boardGamePlaythroughs.playthrough.endDate!,
        from: timePeriodFrom,
        to: timePeriodTo,
      ),
      mostPlayedGames: mostPlayedGames
        ..sort((mostPlayedGame, otherMostPlayedGame) =>
            otherMostPlayedGame.totalNumberOfPlays.compareTo(mostPlayedGame.totalNumberOfPlays)),
      totalGamesLogged: boardGamePlaythroughsInPeriod.length,
      totalGamesPlayed: playthroughsGroupedByGame.length,
      totalPlaytimeInSeconds: boardGamePlaythroughsInPeriod
          .map((bgp) => bgp.playthrough.duration.inSeconds)
          .reduce((a, b) => a + b),
      totalDuelGamesLogged:
          boardGamePlaythroughsInPeriod.where((element) => element.playthrough.isDuel).length,
      totalMultiPlayerGamesLogged: boardGamePlaythroughsInPeriod
          .where((element) => element.playthrough.isMultiPlayerGame)
          .length,
    );
  }

  BoardGamePlaythrough _mapToBoardGamePlaythrough(Playthrough playthrough) {
    return BoardGamePlaythrough(
      playthrough: PlaythroughDetails(
        playthrough: playthrough,
        playerScores: [
          for (final playerId in playthrough.playerIds)
            PlayerScore(
              player: _playersStore.playersById[playerId],
              score: _scores['${playthrough.id}$playerId'] ??
                  Score(
                    id: '',
                    playerId: playerId,
                    boardGameId: playthrough.boardGameId,
                  ),
            )
        ],
      ),
      boardGameDetails: _boardGamesStore.allBoardGamesMap[playthrough.boardGameId]!,
    );
  }

  /// Calculates the [from] and [to] dates for the given [PlayStatsPresetTimePeriod].
  ///
  /// NOTE: [PlayStatsPresetTimePeriod.Custom] will result in the same calculations as
  /// [PlayStatsPresetTimePeriod.LastWeek] as a "default" option. This is an arbitrary decision
  /// of how this method should handle [PlayStatsPresetTimePeriod.Custom] option, which is not
  /// a preset value.
  ({DateTime from, DateTime to}) _calculatePresetTimePeriod(
      PlayStatsPresetTimePeriod presetTimePeriod) {
    final now = clock.now();
    switch (presetTimePeriod) {
      case PlayStatsPresetTimePeriod.Custom:
      case PlayStatsPresetTimePeriod.ThisWeek:
        // For "This Week", we consider the week starting from Monday to Sunday.
        final beginningOfMonday = mostRecentWeekday(now, 1);
        final endOfSunday = beginningOfMonday.add(const Duration(days: 6)).add(_endOfday);
        return (from: beginningOfMonday, to: endOfSunday);
      case PlayStatsPresetTimePeriod.LastWeek:
        final endOfLastSunday = mostRecentWeekday(now, 0).add(_endOfday);
        final beginningOfMonday =
            endOfLastSunday.subtract(const Duration(days: 7)).add(const Duration(seconds: 1));
        return (from: beginningOfMonday, to: endOfLastSunday);
      case PlayStatsPresetTimePeriod.LastMonth:
        final firstDayOfThisMonth = DateTime(now.year, now.month, 1);
        final lastDayOfPreviousMonth = firstDayOfThisMonth.subtract(const Duration(seconds: 1));
        final firstDayOfPreviousMonth = DateTime(now.year, now.month - 1, 1);
        return (from: firstDayOfPreviousMonth, to: lastDayOfPreviousMonth);
      case PlayStatsPresetTimePeriod.ThisMonth:
        return (
          from: DateTime(now.year, now.month),
          to: DateTime(now.year, now.month, now.day).add(_endOfday),
        );
      case PlayStatsPresetTimePeriod.ThisYear:
        return (
          from: DateTime(now.year),
          to: DateTime(now.year, now.month, now.day).add(_endOfday),
        );
      case PlayStatsPresetTimePeriod.AllTime:
        final firstPlay = finishedPlaythroughs.map((playthrough) => playthrough.startDate).minOrNull;
        final firstDay = firstPlay ?? now;
        return (
          from: DateTime(firstDay.year, firstDay.month, firstDay.day),
          to: DateTime(now.year, now.month, now.day).add(_endOfday),
        );
      case PlayStatsPresetTimePeriod.LastYear:
        final firstDayOfThisYear = DateTime(now.year, 1, 1);
        final lastDayOfPreviousYear = firstDayOfThisYear.subtract(const Duration(seconds: 1));
        final firstDayOfPreviousYear = DateTime(now.year - 1, 1, 1);
        return (from: firstDayOfPreviousYear, to: lastDayOfPreviousYear);
    }
  }
}
