
import 'package:board_games_companion/extensions/date_time_extensions.dart';
import 'package:board_games_companion/pages/plays/historical_playthrough.dart';
import 'package:board_games_companion/pages/plays/most_played_game.dart';
import 'package:board_games_companion/pages/plays/plays_stats_visual_states.dart';
import 'package:board_games_companion/widgets/common/section_header.dart';
import 'package:clock/clock.dart';
import 'package:flutter/material.dart';
import 'package:flutter_mobx/flutter_mobx.dart';
import 'package:intl/intl.dart';
import 'package:mobx/mobx.dart';
import 'package:sliver_tools/sliver_tools.dart';
import 'package:sprintf/sprintf.dart';

import '../../common/app_colors.dart';
import '../../common/app_icons.dart';
import '../../common/app_language.dart';
import '../../common/app_styles.dart';
import '../../common/app_text.dart';
import '../../common/app_theme.dart';
import '../../common/dimensions.dart';
import '../../common/enums/plays_stats_preset_time_period.dart';
import '../../common/enums/plays_tab.dart';
import '../../extensions/int_extensions.dart';
import '../../injectable.dart';
import '../../models/hive/board_game_details.dart';
import '../../models/hive/player.dart';
import '../../models/navigation/board_game_details_page_arguments.dart';
import '../../models/navigation/edit_playthrough_page_arguments.dart';
import '../../models/navigation/playthroughs_page_arguments.dart';
import '../../models/play_search.dart';
import '../../models/play_stats_filter.dart';
import '../../services/expansions_service.dart';
import '../../stores/community_plays_store.dart';
import '../../widgets/board_games/board_game_tile.dart';
import '../../widgets/common/app_bar/app_bar_bottom_tab.dart';
import '../../widgets/common/app_icon.dart';
import '../../widgets/common/coop_icon.dart';
import '../../widgets/common/default_icon.dart';
import '../../widgets/common/elevated_icon_button.dart';
import '../../widgets/common/empty_page_information_panel.dart';
import '../../widgets/common/loading_indicator_widget.dart';
import '../../widgets/common/notification_bell.dart';
import '../../widgets/common/panel_container.dart';
import '../../widgets/common/slivers/bgc_sliver_title_header_delegate.dart';
import '../../widgets/common/stats/vertical_statistics_item.dart';
import '../../widgets/player_statistics/play_search_bar.dart';
import '../board_game_details/board_game_details_page.dart';
import '../community/community_history_card.dart';
import '../edit_playthrough/edit_playthrough_page.dart';
import '../game_suggestions/game_suggestions_page.dart';
import '../home/home_page.dart';
import '../playthroughs/playthroughs_page.dart';
import '../statistics/statistics_page.dart';
import 'board_game_playthrough.dart';
import 'plays_view_model.dart';
import 'time_period.dart';

class PlaysPage extends StatefulWidget {
  const PlaysPage({
    required this.viewModel,
    super.key,
  });

  final PlaysViewModel viewModel;

  @override
  State<PlaysPage> createState() => _PlaysPageState();
}

class _PlaysPageState extends State<PlaysPage> with SingleTickerProviderStateMixin {
  late TabController _tabController;

  PlaySearch _search = const PlaySearch();

  @override
  void initState() {
    super.initState();

    _tabController = TabController(
      length: PlaysTab.values.length,
      vsync: this,
      initialIndex: widget.viewModel.selectedTab.index,
    );
    _tabController
        .addListener(() => widget.viewModel.setSelectTab(PlaysTab.values[_tabController.index]));

    widget.viewModel.loadData();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Observer(
        builder: (_) {
          switch (widget.viewModel.futureLoadData?.status ?? FutureStatus.pending) {
            case FutureStatus.pending:
            case FutureStatus.rejected:
              return CustomScrollView(
                slivers: [
                  Observer(
                    builder: (_) {
                      return _AppBar(
                        selectedTab: widget.viewModel.selectedTab,
                        tabController: _tabController,
                        onTabSelected: (tabIndex) => widget.viewModel.trackTabChange(tabIndex),
                      );
                    },
                  ),
                  const SliverFillRemaining(child: LoadingIndicator()),
                ],
              );
            case FutureStatus.fulfilled:
              return CustomScrollView(
                slivers: [
                  Observer(
                    builder: (_) {
                      return _AppBar(
                        selectedTab: widget.viewModel.selectedTab,
                        tabController: _tabController,
                        onTabSelected: (tabIndex) => widget.viewModel.trackTabChange(tabIndex),
                      );
                    },
                  ),
                  Observer(
                    builder: (BuildContext context) {
                      return switch (widget.viewModel.selectedTab) {
                        PlaysTab.history => Observer(
                          builder: (_) => _HistoryTab(
                            plays: widget.viewModel.plays,
                            playedGames: widget.viewModel.playedGames,
                            players: widget.viewModel.playersWithPlays,
                            firstYear: widget.viewModel.firstYear,
                            search: _search,
                            onSearchChanged: (search) => setState(() => _search = search),
                          ),
                        ),
                        PlaysTab.statistics => _StatisticsTab(
                          visualState: widget.viewModel.playsStatsVisualState,
                          onPresetTimePeriodChanged: (presetTimePeriod) =>
                              widget.viewModel.updatePlaysPresetTimePeriod(presetTimePeriod),
                          onCustomTimePeriodChanged: (DateTimeRange timePeriodDateTimeRange) =>
                              widget.viewModel.updatePlaysCustomTimePeriod(timePeriodDateTimeRange),
                        ),
                      };
                    },
                  ),
                ],
              );
          }
        },
      );
}

class _StatisticsTab extends StatelessWidget {
  const _StatisticsTab({
    required this.visualState,
    required this.onPresetTimePeriodChanged,
    required this.onCustomTimePeriodChanged,
  });

  final PlaysStatsVisualState visualState;
  final void Function(PlayStatsPresetTimePeriod? presetTimePeriod) onPresetTimePeriodChanged;
  final void Function(DateTimeRange timePeriodDateTimeRange) onCustomTimePeriodChanged;

  @override
  Widget build(BuildContext context) => visualState.when(
        empty: () => const _NoPlaysStatsSliver(),
        init: () => const _LoadingPlaysStatsSliver(),
        loading: () => const _LoadingPlaysStatsSliver(),
        stats: (
          TimePeriod timePeriod,
          List<MostPlayedGame> mostPlayedGames,
          int totalGamesLogged,
          int totalGamesPlayed,
          int totalPlaytimeInSeconds,
          int totalDuelGamesLogged,
          int totalMultiPlayerGamesLogged,
        ) =>
            _PlaysStats(
          timePeriod: timePeriod,
          mostPlayedGames: mostPlayedGames,
          totalDuelGamesLogged: totalDuelGamesLogged,
          totalGamesLogged: totalGamesLogged,
          totalGamesPlayed: totalGamesPlayed,
          totalMultiPlayerGamesLogged: totalMultiPlayerGamesLogged,
          totalPlaytimeInSeconds: totalPlaytimeInSeconds,
          onPresetTimePeriodChanged: onPresetTimePeriodChanged,
          onCustomTimePeriodChanged: (timePeriodDateTimeRange) =>
              onCustomTimePeriodChanged(timePeriodDateTimeRange),
        ),
        noStatsInPeriod: (TimePeriod timePeriod) => _NoStatsInPeriodSliver(
          timePeriod: timePeriod,
          onPresetTimePeriodChanged: onPresetTimePeriodChanged,
          onCustomTimePeriodChanged: (timePeriodDateTimeRange) =>
              onCustomTimePeriodChanged(timePeriodDateTimeRange),
        ),
      );
}

class _PlaysStats extends StatelessWidget {
  const _PlaysStats({
    required this.timePeriod,
    required this.mostPlayedGames,
    required this.totalGamesLogged,
    required this.totalGamesPlayed,
    required this.totalPlaytimeInSeconds,
    required this.totalDuelGamesLogged,
    required this.totalMultiPlayerGamesLogged,
    required this.onPresetTimePeriodChanged,
    required this.onCustomTimePeriodChanged,
  });

  final TimePeriod timePeriod;
  final List<MostPlayedGame> mostPlayedGames;
  final int totalGamesLogged;
  final int totalGamesPlayed;
  final int totalPlaytimeInSeconds;
  final int totalDuelGamesLogged;
  final int totalMultiPlayerGamesLogged;
  final void Function(PlayStatsPresetTimePeriod? presetTimePeriod) onPresetTimePeriodChanged;
  final void Function(DateTimeRange timePeriodDateTimeRange) onCustomTimePeriodChanged;

  @override
  Widget build(BuildContext context) => MultiSliver(
        children: [
          _PageLink(
            icon: AppIcons.statistics,
            title: AppText.statisticsAll,
            pageRoute: StatisticsPage.pageRoute,
          ),
          SliverPersistentHeader(
            delegate: BgcSliverTitleHeaderDelegate.title(
              primaryTitle: AppText.playsPageOverallStatsTimePeriodSectionTitle,
            ),
          ),
          SliverToBoxAdapter(
            child: Observer(
              builder: (_) => _TimePeriodSection(
                timePeriod: timePeriod,
                onPresetTimePeriodChanged: (presetTimePeriod) =>
                    onPresetTimePeriodChanged(presetTimePeriod),
                onCustomTimePeriodChanged: (timePeriodDateTimeRange) =>
                    onCustomTimePeriodChanged(timePeriodDateTimeRange),
              ),
            ),
          ),
          SliverPersistentHeader(
            delegate: BgcSliverTitleHeaderDelegate.title(
              primaryTitle: AppText.playsPageOverallStatsMostPlayedGameSectionTitle,
            ),
          ),
          SliverToBoxAdapter(
            child: Observer(
              builder: (_) => _MostPlayedGamesSection(
                mostPlayedGames: mostPlayedGames,
              ),
            ),
          ),
          SliverPersistentHeader(
            delegate: BgcSliverTitleHeaderDelegate.title(
              primaryTitle: AppText.playsPageOverallStatsTotalsSectionTitle,
            ),
          ),
          SliverToBoxAdapter(
            child: Observer(
              builder: (_) => _OverallStatsSection(
                totalGamesLogged: totalGamesLogged,
                totalGamesPlayed: totalGamesPlayed,
                totalPlaytimeInSeconds: totalPlaytimeInSeconds,
                totalDuelGamesLogged: totalDuelGamesLogged,
                totalMultiPlayerGamesLogged: totalMultiPlayerGamesLogged,
              ),
            ),
          ),
          // TODO Add games distribution section in later iterations
          // SliverPersistentHeader(
          //   delegate: BgcSliverTitleHeaderDelegate.title(
          //     primaryTitle: AppText.playsPageOverallStatsGamesPlayedDistributionSctionTitle,
          //   ),
          // ),
          // SliverToBoxAdapter(
          //   child: Observer(
          //     builder: (_) {
          //       return const _GamesPlayedDistributionSection();
          //     },
          //   ),
          // ),
        ],
      );
}

class _PageLink extends StatelessWidget {
  const _PageLink({
    required this.icon,
    required this.title,
    required this.pageRoute,
  });

  final IconData icon;
  final String title;
  final String pageRoute;

  @override
  Widget build(BuildContext context) => SliverToBoxAdapter(
        child: Padding(
          padding: const EdgeInsets.all(Dimensions.standardSpacing),
          child: Center(
            child: ElevatedIconButton(
              icon: DefaultIcon(icon),
              title: title,
              onPressed: () => Navigator.pushNamed(context, pageRoute),
            ),
          ),
        ),
      );
}

class _NoStatsInPeriodSliver extends StatelessWidget {
  const _NoStatsInPeriodSliver({
    required this.timePeriod,
    required this.onPresetTimePeriodChanged,
    required this.onCustomTimePeriodChanged,
  });

  final TimePeriod timePeriod;
  final void Function(PlayStatsPresetTimePeriod? presetTimePeriod) onPresetTimePeriodChanged;
  final void Function(DateTimeRange timePeriodDateTimeRange) onCustomTimePeriodChanged;

  @override
  Widget build(BuildContext context) {
    return MultiSliver(
      children: [
        SliverPersistentHeader(
          delegate: BgcSliverTitleHeaderDelegate.title(
            primaryTitle: AppText.playsPageOverallStatsTimePeriodSectionTitle,
          ),
        ),
        _TimePeriodSection(
          timePeriod: timePeriod,
          onPresetTimePeriodChanged: onPresetTimePeriodChanged,
          onCustomTimePeriodChanged: (timePeriodDateTimeRange) =>
              onCustomTimePeriodChanged(timePeriodDateTimeRange),
        ),
        // Consider using fill up space sliver
        const _NoPlaysInPeriodEmptyPageSliver()
      ],
    );
  }
}

class _NoPlaysStatsSliver extends StatelessWidget {
  const _NoPlaysStatsSliver();

  @override
  Widget build(BuildContext context) {
    return SliverPadding(
      padding: EdgeInsets.symmetric(
        vertical: Dimensions.standardSpacing,
        horizontal: Dimensions.doubleStandardSpacing,
      ),
      sliver: SliverToBoxAdapter(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            SizedBox(height: Dimensions.emptyPageTitleTopSpacing),
            EmptyPageInformationPanel(
              title: AppText.playsPageOverallStatsNoPlayesTitle,
              icon: AppIcon(
                AppIcons.play,
                size: Dimensions.emptyPageTitleIconSize,
                color: AppColors.accentColor,
              ),
              subtitle: AppText.playsPageOverallStatsNoPlayesSubtitle,
            ),
            SizedBox(height: Dimensions.doubleStandardSpacing),
          ],
        ),
      ),
    );
  }
}

class _NoPlaysInPeriodEmptyPageSliver extends StatelessWidget {
  const _NoPlaysInPeriodEmptyPageSliver();

  @override
  Widget build(BuildContext context) {
    return SliverPadding(
      padding: EdgeInsets.symmetric(
        vertical: Dimensions.standardSpacing,
        horizontal: Dimensions.doubleStandardSpacing,
      ),
      sliver: SliverToBoxAdapter(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            SizedBox(height: Dimensions.emptyPageTitleTopSpacing),
            EmptyPageInformationPanel(
              title: AppText.playsPageOverallStatsTimePeriodTitle,
              icon: AppIcon(
                AppIcons.statistics,
                size: Dimensions.emptyPageTitleIconSize,
                color: AppColors.accentColor,
              ),
              subtitle: AppText.playsPageOverallStatsTimePeriodSubtitle,
            ),
            SizedBox(height: Dimensions.doubleStandardSpacing),
          ],
        ),
      ),
    );
  }
}

class _LoadingPlaysStatsSliver extends StatelessWidget {
  const _LoadingPlaysStatsSliver();

  @override
  Widget build(BuildContext context) {
    return const SliverFillRemaining(child: LoadingIndicator());
  }
}

class _TimePeriodSection extends StatelessWidget {
  const _TimePeriodSection({
    required this.timePeriod,
    required this.onPresetTimePeriodChanged,
    required this.onCustomTimePeriodChanged,
  });

  final TimePeriod timePeriod;
  final void Function(PlayStatsPresetTimePeriod? presetTimePeriod) onPresetTimePeriodChanged;
  final void Function(DateTimeRange timePeriodDateTimeRange) onCustomTimePeriodChanged;

  static DateFormat get _timePeriodDateFormat => DateFormat.yMMMd();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(Dimensions.standardSpacing),
      child: Row(
        children: [
          Expanded(
            child: DropdownButton<PlayStatsPresetTimePeriod>(
              iconEnabledColor: AppColors.accentColor,
              iconSize: 42,
              value: timePeriod.presetTimePeriod,
              underline: const SizedBox.shrink(),
              isExpanded: true,
              items: [
                for (final presetTimePeriod in PlayStatsPresetTimePeriod.values)
                  DropdownMenuItem<PlayStatsPresetTimePeriod>(
                    value: presetTimePeriod,
                    child: Text(
                      _presetTimePeriodLabel(presetTimePeriod),
                      style: AppTheme.theme.textTheme.bodyLarge!,
                    ),
                  ),
              ],
              onChanged: (PlayStatsPresetTimePeriod? value) =>
                  value == PlayStatsPresetTimePeriod.Custom
                      ? _pickCustomTimePeriodRange(context)
                      : onPresetTimePeriodChanged(value),
            ),
          ),
          const SizedBox(width: Dimensions.doubleStandardSpacing),
          Column(
            children: [
              IconButton(
                onPressed: () => _pickCustomTimePeriodRange(context),
                icon: const AppIcon(AppIcons.calendar, size: 32),
              ),
              Text(
                sprintf(
                  AppText.playsPageOverallStatsTimePeriodDatesFormat,
                  [
                    _timePeriodDateFormat.format(timePeriod.from),
                    _timePeriodDateFormat.format(timePeriod.to)
                  ],
                ),
              ),
              Text(
                sprintf(
                  AppText.playsPageOverallStatsTimePeriodInDaysFormat,
                  [timePeriod.daysInPeriod],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  String _presetTimePeriodLabel(PlayStatsPresetTimePeriod presetTimePeriod) =>
      switch (presetTimePeriod) {
        PlayStatsPresetTimePeriod.ThisWeek => AppText.playsPageOverallStatsTimePeriodThisWeek,
        PlayStatsPresetTimePeriod.LastWeek => AppText.playsPageOverallStatsTimePeriodLastWeek,
        PlayStatsPresetTimePeriod.ThisMonth => AppText.playsPageOverallStatsTimePeriodThisMonth,
        PlayStatsPresetTimePeriod.LastMonth => AppText.playsPageOverallStatsTimePeriodLastMonth,
        PlayStatsPresetTimePeriod.ThisYear => AppText.playsPageOverallStatsTimePeriodThisYear,
        PlayStatsPresetTimePeriod.LastYear => AppText.playsPageOverallStatsTimePeriodLastYear,
        PlayStatsPresetTimePeriod.AllTime => AppText.playsPageOverallStatsTimePeriodAllTime,
        PlayStatsPresetTimePeriod.Custom => AppText.playsPageOverallStatsTimePeriodCustom,
      };

  Future<void> _pickCustomTimePeriodRange(BuildContext context) async {
    final DateTime now = clock.now();
    final pickedDateRange = await showDateRangePicker(
      context: context,
      firstDate: timePeriod.earliestPlaythrough.isAfter(timePeriod.from)
          ? timePeriod.from
          : timePeriod.earliestPlaythrough,
      lastDate: now,
      // Specifying Great Britains locale to enforce Monday as the first day
      // as that's how the periods are being calculated (Monday - Sunday)
      locale: appLanguage.locale,
      initialDateRange: DateTimeRange(
        start: timePeriod.from,
        end: timePeriod.to.isAfter(now) ? now : timePeriod.to,
      ),
      currentDate: timePeriod.from,
      helpText: AppText.playsPageOverallStatsTimePeriodPickerHelpText,
      builder: (_, Widget? child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: Theme.of(context).colorScheme.copyWith(
                  primary: AppColors.accentColor,
                ),
          ),
          child: child!,
        );
      },
    );

    if (pickedDateRange == null) {
      return;
    }

    onCustomTimePeriodChanged(pickedDateRange);
  }

  // Future<void> _pickFromDate(BuildContext context) async {
  //   final DateTime now = DateTime.now();
  //   final DateTime? newStartDate = await showDatePicker(
  //     context: context,
  //     initialDate: widget.viewModel.playthroughStartTime,
  //     firstDate: now.add(const Duration(days: -Constants.daysInTenYears)),
  //     lastDate: now,
  //     currentDate: now,
  //     helpText: 'Pick a playthrough date',
  //     builder: (_, Widget? child) {
  //       return Theme(
  //         data: Theme.of(context).copyWith(
  //           colorScheme: Theme.of(context).colorScheme.copyWith(
  //                 primary: AppColors.accentColor,
  //               ),
  //         ),
  //         child: child!,
  //       );
  //     },
  //   );

  //   if (newStartDate == null) {
  //     return;
  //   }

  //   widget.viewModel.updateStartDate(newStartDate);
  // }
}

class _MostPlayedGamesSection extends StatelessWidget {
  const _MostPlayedGamesSection({
    required this.mostPlayedGames,
  });

  static const double _iconSize = 24;
  static const TextStyle _textStyle = TextStyle(fontSize: Dimensions.standardFontSize);

  final List<MostPlayedGame> mostPlayedGames;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: Dimensions.mostPlayedGamesImageHeight + Dimensions.standardSpacing * 2,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemBuilder: (context, int index) {
          final mostPlayedGame = mostPlayedGames[index].boardGameDetails;
          return Padding(
            padding: EdgeInsets.only(
              left: index == 0 ? Dimensions.standardSpacing : 0,
              top: Dimensions.standardSpacing,
              bottom: Dimensions.standardSpacing,
              right: index == mostPlayedGames.length - 1 ? Dimensions.standardSpacing : 0,
            ),
            child: Row(
              children: [
                SizedBox(
                  width: Dimensions.mostPlayedGamesImageHeight,
                  child: BoardGameTile(
                    id: mostPlayedGame.id,
                    name: mostPlayedGame.name,
                    imageUrl: mostPlayedGame.imageUrl ?? '',
                    rank: index + 1,
                    onTap: () async => Navigator.pushNamed(
                      context,
                      PlaythroughsPage.pageRoute,
                      arguments: PlaythroughsPageArguments(
                        boardGameDetails: mostPlayedGame,
                        boardGameImageHeroId: mostPlayedGame.id,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: Dimensions.halfStandardSpacing),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    VerticalStatisticsItem.withIcon(
                      text: sprintf(
                        AppText.playsPageOverallStatsTotalPlayedGamesFormat,
                        [mostPlayedGames[index].totalNumberOfPlays],
                      ),
                      textStyle: _textStyle,
                      icon: AppIcons.play,
                      iconColor: AppColors.playedGamesStatColor,
                      iconSize: _iconSize,
                    ),
                    const SizedBox(height: Dimensions.halfStandardSpacing),
                    VerticalStatisticsItem.withIcon(
                      icon: AppIcons.duration,
                      iconColor: AppColors.highscoreStatColor,
                      iconSize: _iconSize,
                      text: mostPlayedGames[index].totalTimePlayedInSeconds.toPlaytimeDuration(),
                      textStyle: _textStyle,
                    ),
                  ],
                ),
              ],
            ),
          );
        },
        separatorBuilder: (BuildContext context, int index) =>
            const SizedBox(width: Dimensions.doubleStandardSpacing),
        itemCount: mostPlayedGames.length,
      ),
    );
  }
}

class _OverallStatsSection extends StatelessWidget {
  const _OverallStatsSection({
    required this.totalGamesLogged,
    required this.totalGamesPlayed,
    required this.totalPlaytimeInSeconds,
    required this.totalDuelGamesLogged,
    required this.totalMultiPlayerGamesLogged,
  });

  final int totalGamesLogged;
  final int totalGamesPlayed;
  final int totalPlaytimeInSeconds;
  final int totalDuelGamesLogged;
  final int totalMultiPlayerGamesLogged;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(Dimensions.standardSpacing),
      child: Row(
        children: <Widget>[
          Column(
            children: <Widget>[
              VerticalStatisticsItem.withIcon(
                text: totalGamesLogged.toString(),
                icon: AppIcons.play,
                iconColor: AppColors.playedGamesStatColor,
                subtitle: AppText.playsPageOverallStatsTotalGamesLogged,
              ),
              const SizedBox(height: Dimensions.doubleStandardSpacing),
              VerticalStatisticsItem.withSmallIcon(
                text: totalGamesPlayed.toString(),
                icon: AppIcons.differentGames,
                iconColor: AppColors.averagePlayerCountStatColor,
                subtitle: AppText.playsPageOverallStatsTotalPlayedGames,
              ),
            ],
          ),
          const Spacer(),
          Column(
            children: <Widget>[
              VerticalStatisticsItem.withIcon(
                text: totalPlaytimeInSeconds.toPlaytimeDuration(),
                icon: AppIcons.duration,
                iconColor: AppColors.highscoreStatColor,
                subtitle: AppText.playsPageOverallStatsTotalPlaytime,
              ),
            ],
          ),
          const Spacer(),
          Column(
            children: <Widget>[
              VerticalStatisticsItem.withIcon(
                text: totalDuelGamesLogged.toString(),
                icon: AppIcons.duel,
                iconColor: AppColors.averagePlaytimeStatColor,
                subtitle: AppText.playsPageOverallStatsTotalDuels,
              ),
              const SizedBox(height: Dimensions.doubleStandardSpacing),
              VerticalStatisticsItem.withSmallIcon(
                text: totalMultiPlayerGamesLogged.toString(),
                icon: AppIcons.allPlayers,
                iconColor: AppColors.totalPlaytimeStatColor,
                subtitle: AppText.playsPageOverallStatsTotalMultiplePlayerGames,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

// class _GamesPlayedDistributionSection extends StatelessWidget {
//   const _GamesPlayedDistributionSection();

//   @override
//   Widget build(BuildContext context) {
//     return Container();
//   }
// }

// class _PlayerCharts extends StatefulWidget {
//   const _PlayerCharts({
//     required this.playerCountPercentage,
//   });

//   final List<PlayerCountStatistics> playerCountPercentage;
//   final List<PlayerWinsStatistics>? playerWinsPercentage;

//   @override
//   State<_PlayerCharts> createState() => _PlayerChartsState();
// }

// class _PlayerChartsState extends State<_PlayerCharts> {
//   late Map<int, Color> playerCountChartColors;
//   late Map<Player, Color> playerWinsChartColors;

//   static const double _chartSize = 160;

//   @override
//   void initState() {
//     super.initState();
//   }

//   @override
//   Widget build(BuildContext context) {
//     // TODO MK Probalby not best to calculate this with every build
//     //         Need a better state control strategy (mobx?)
//     playerCountChartColors = {};
//     playerWinsChartColors = {};
//     int i = 0;
//     for (final PlayerCountStatistics playeCountStatistics in widget.playerCountPercentage) {
//       playerCountChartColors[playeCountStatistics.numberOfPlayers] =
//           AppColors.chartColorPallete[i++ % AppColors.chartColorPallete.length];
//     }
//     if (widget.playerWinsPercentage != null) {
//       i = 0;
//       for (final PlayerWinsStatistics playerWinsStatistics in widget.playerWinsPercentage!) {
//         playerWinsChartColors[playerWinsStatistics.player] =
//             AppColors.chartColorPallete[i++ % AppColors.chartColorPallete.length];
//       }
//     }

//     return Column(
//       crossAxisAlignment: CrossAxisAlignment.start,
//       children: <Widget>[
//         const SizedBox(height: Dimensions.halfStandardSpacing),
//         Row(
//           children: <Widget>[
//             SizedBox(
//               height: _chartSize,
//               width: _chartSize,
//               child: PieChart(
//                 PieChartData(
//                   sections: <PieChartSectionData>[
//                     for (final PlayerCountStatistics playeCountStatistics
//                         in widget.playerCountPercentage)
//                       PieChartSectionData(
//                         value: playeCountStatistics.gamesPlayedPercentage,
//                         title: '${playeCountStatistics.numberOfGamesPlayed}',
//                         color: playerCountChartColors[playeCountStatistics.numberOfPlayers],
//                       ),
//                   ],
//                 ),
//               ),
//             ),
//             const Spacer(),
//             if (widget.playerWinsPercentage != null)
//               SizedBox(
//                 height: _chartSize,
//                 width: _chartSize,
//                 child: PieChart(
//                   PieChartData(
//                     sections: <PieChartSectionData>[
//                       for (final PlayerWinsStatistics playeWinsStatistics
//                           in widget.playerWinsPercentage!)
//                         PieChartSectionData(
//                           value: playeWinsStatistics.winsPercentage,
//                           title: '${playeWinsStatistics.numberOfWins}',
//                           color: playerWinsChartColors[playeWinsStatistics.player],
//                         ),
//                     ],
//                   ),
//                 ),
//               ),
//           ],
//         ),
//         const SizedBox(height: Dimensions.halfStandardSpacing),
//         Row(
//           crossAxisAlignment: CrossAxisAlignment.start,
//           children: <Widget>[
//             Column(
//               mainAxisSize: MainAxisSize.max,
//               mainAxisAlignment: MainAxisAlignment.start,
//               crossAxisAlignment: CrossAxisAlignment.start,
//               children: <Widget>[
//                 for (final PlayerCountStatistics playeCountStatistics
//                     in widget.playerCountPercentage)
//                   Padding(
//                     padding: const EdgeInsets.only(bottom: Dimensions.standardSpacing),
//                     child: Row(
//                       children: <Widget>[
//                         ChartLegendBox(
//                             color: playerCountChartColors[playeCountStatistics.numberOfPlayers]!),
//                         const SizedBox(width: Dimensions.halfStandardSpacing),
//                         RichText(
//                           text: TextSpan(
//                             children: [
//                               TextSpan(
//                                 text: sprintf(
//                                   playeCountStatistics.numberOfPlayers > 1
//                                       ? AppText
//                                           .playthroughsStatisticsPagePlayerCountChartLegendFormatPlural
//                                       : AppText
//                                           .playthroughsStatisticsPagePlayerCountChartLegendFormatSingular,
//                                   [
//                                     playeCountStatistics.numberOfPlayers,
//                                   ],
//                                 ),
//                               ),
//                               TextSpan(
//                                 text:
//                                     ' [${(playeCountStatistics.gamesPlayedPercentage * 100).toStringAsFixed(0)}%]',
//                                 style: AppTheme.theme.textTheme.titleMedium,
//                               ),
//                             ],
//                           ),
//                         ),
//                       ],
//                     ),
//                   ),
//               ],
//             ),
//             const Spacer(),
//             if (widget.playerWinsPercentage != null)
//               Column(
//                 mainAxisSize: MainAxisSize.max,
//                 mainAxisAlignment: MainAxisAlignment.start,
//                 crossAxisAlignment: CrossAxisAlignment.end,
//                 children: <Widget>[
//                   for (final PlayerWinsStatistics playerWinsStatistics
//                       in widget.playerWinsPercentage!)
//                     Padding(
//                       padding: const EdgeInsets.only(bottom: Dimensions.standardSpacing),
//                       child: Row(
//                         children: <Widget>[
//                           RichText(
//                             text: TextSpan(
//                               children: [
//                                 TextSpan(text: '${playerWinsStatistics.player.name} '),
//                                 TextSpan(
//                                   text:
//                                       '[${(playerWinsStatistics.winsPercentage * 100).toStringAsFixed(0)}%]',
//                                   style: AppTheme.theme.textTheme.titleMedium,
//                                 ),
//                               ],
//                             ),
//                           ),
//                           const SizedBox(width: Dimensions.halfStandardSpacing),
//                           ChartLegendBox(
//                             color: playerWinsChartColors[playerWinsStatistics.player]!,
//                           ),
//                         ],
//                       ),
//                     ),
//                 ],
//               ),
//           ],
//         ),
//       ],
//     );
//   }
// }

class _HistoricalPlaythroughSliverList extends StatelessWidget {
  const _HistoricalPlaythroughSliverList({
    required this.historicalPlaythroughs,
  });

  final List<HistoricalPlaythrough> historicalPlaythroughs;

  @override
  Widget build(BuildContext context) => SliverList(
          delegate: SliverChildBuilderDelegate(
        (context, index) {
          final isLast = index == historicalPlaythroughs.length - 1;
          final historicalPlaythrough = historicalPlaythroughs[index].when(
            withDateHeader: (playedOn, boardGamePlaythroughs) =>
                _HistoricalPlaythroughItem.withDateHeader(
              boardGamePlaythrough: boardGamePlaythroughs,
              playedOn: playedOn,
            ),
            withoutDateHeader: (boardGamePlaythroughs) =>
                _HistoricalPlaythroughItem.withoutDateHeader(
              boardGamePlaythrough: boardGamePlaythroughs,
            ),
          );

          if (isLast) {
            return Column(
              children: [
                historicalPlaythrough,
                const SizedBox(height: Dimensions.bottomTabTopHeight)
              ],
            );
          }

          return historicalPlaythrough;
        },
        childCount: historicalPlaythroughs.length,
      ));
}

class _HistoricalPlaythroughItem extends StatelessWidget {
  const _HistoricalPlaythroughItem._({
    required this.boardGamePlaythrough,
    this.playedOn,
  }) : super();

  factory _HistoricalPlaythroughItem.withoutDateHeader({
    required BoardGamePlaythrough boardGamePlaythrough,
  }) =>
      _HistoricalPlaythroughItem._(boardGamePlaythrough: boardGamePlaythrough);

  factory _HistoricalPlaythroughItem.withDateHeader({
    required BoardGamePlaythrough boardGamePlaythrough,
    required DateTime playedOn,
  }) =>
      _HistoricalPlaythroughItem._(
        boardGamePlaythrough: boardGamePlaythrough,
        playedOn: playedOn,
      );

  static const double _playthroughContainerHeight = 112;

  final BoardGamePlaythrough boardGamePlaythrough;
  final DateTime? playedOn;

  @override
  Widget build(BuildContext context) {
    final playthroughTile = Padding(
      padding: const EdgeInsets.only(
        bottom: Dimensions.standardSpacing,
        left: Dimensions.standardSpacing,
        right: Dimensions.standardSpacing,
      ),
      child: PanelContainer(
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(AppStyles.panelContainerCornerRadius),
            onTap: () => _navigateToEditPlaythrough(
              context,
              boardGamePlaythrough.boardGameDetails.id,
              boardGamePlaythrough.playthrough.id,
            ),
            child: Padding(
              padding: const EdgeInsets.all(Dimensions.standardSpacing),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    height: _playthroughContainerHeight,
                    child: Row(
                      children: [
                        SizedBox(
                          height: Dimensions.collectionSearchResultBoardGameImageHeight,
                          width: Dimensions.collectionSearchResultBoardGameImageWidth,
                          child: BoardGameTile(
                            id: boardGamePlaythrough.id,
                            imageUrl: boardGamePlaythrough.boardGameDetails.thumbnailUrl ?? '',
                          ),
                        ),
                        const SizedBox(width: Dimensions.standardSpacing),
                        Expanded(
                          child: _PlaythroughDetails(
                            boardGamePlaythrough: boardGamePlaythrough,
                            hasNotes: boardGamePlaythrough.playthrough.hasNotes,
                            notesTotal: boardGamePlaythrough.playthrough.notesTotal,
                          ),
                        ),
                        _PlaythroughActions(
                          onTapBoardGameDetails: () =>
                              _navigateToBoardGameDetails(context, boardGamePlaythrough),
                          onTapPlaythroughs: () =>
                              _navigateToPlaythrough(context, boardGamePlaythrough),
                        ),
                      ],
                    ),
                  )
                ],
              ),
            ),
          ),
        ),
      ),
    );

    if (playedOn == null) {
      return playthroughTile;
    }

    return Column(
      children: [
        SectionHeader.title(title: playedOn!.toHistoricalPlaythroughHeaderFormat()),
        const SizedBox(height: Dimensions.standardSpacing),
        playthroughTile,
      ],
    );
  }

  Future<void> _navigateToPlaythrough(
    BuildContext context,
    BoardGamePlaythrough boardGamePlaythrough,
  ) =>
      Navigator.pushNamed(
        context,
        PlaythroughsPage.pageRoute,
        arguments: PlaythroughsPageArguments(
          boardGameDetails: boardGamePlaythrough.boardGameDetails,
          boardGameImageHeroId: boardGamePlaythrough.id,
        ),
      );

  void _navigateToBoardGameDetails(
    BuildContext context,
    BoardGamePlaythrough boardGamePlaythrough,
  ) {
    Navigator.pushNamed(
      context,
      BoardGamesDetailsPage.pageRoute,
      arguments: BoardGameDetailsPageArguments(
        boardGameId: boardGamePlaythrough.boardGameDetails.id,
        boardGameImageHeroId: boardGamePlaythrough.id,
        navigatingFromType: PlaysPage,
      ),
    );
  }

  void _navigateToEditPlaythrough(
    BuildContext context,
    String boardGameId,
    String playthroughId,
  ) {
    Navigator.pushNamed(
      context,
      EditPlaythroughPage.pageRoute,
      arguments: EditPlaythroughPageArguments(
        boardGameId: boardGameId,
        playthroughId: playthroughId,
        goBackPageRoute: HomePage.pageRoute,
      ),
    );
  }
}

class _PlaythroughDetails extends StatelessWidget {
  const _PlaythroughDetails({
    required this.boardGamePlaythrough,
    required this.hasNotes,
    required this.notesTotal,
  });

  static const double _playthroughStatsIconSize = 16;
  static const double _playthroughStatsSmallIconSize = _playthroughStatsIconSize - 4;

  final BoardGamePlaythrough boardGamePlaythrough;
  final bool hasNotes;
  final int notesTotal;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Observer(
          builder: (_) => Text(
            [
              boardGamePlaythrough.boardGameDetails.name,
              ...getIt<ExpansionsService>().expansionNames(boardGamePlaythrough.playthrough.id),
            ].join(' + '),
            overflow: TextOverflow.ellipsis,
            style: AppTheme.theme.textTheme.bodyLarge,
          ),
        ),
        const SizedBox(height: Dimensions.standardSpacing),
        _PlaythroughGeneralStats(
          icon: isCoopGame(boardGamePlaythrough.boardGameDetails)
              ? const CoopIcon(size: _playthroughStatsIconSize)
              : const AppIcon(AppIcons.trophy, size: _playthroughStatsSmallIconSize),
          statistic: boardGamePlaythrough.gameResultTextFormatted,
          overflow: TextOverflow.ellipsis,
        ),
        _PlaythroughGeneralStats(
          icon: const AppIcon(AppIcons.players, size: _playthroughStatsIconSize),
          statistic: '${boardGamePlaythrough.playthrough.playerScores.length} '
              '${tr('players', 'joueurs')}',
        ),
        _PlaythroughGeneralStats(
          icon: const AppIcon(AppIcons.duration, size: _playthroughStatsIconSize),
          statistic: boardGamePlaythrough.playthrough.duration.inSeconds
              .toPlaytimeDuration(showSeconds: false),
        ),
        if (hasNotes)
          _PlaythroughGeneralStats(
            icon: const AppIcon(AppIcons.note, size: _playthroughStatsIconSize),
            statistic: sprintf(
                notesTotal > 1
                    ? AppText.playPageHistoryTabPlaythroughNotesFormat
                    : AppText.playPageHistoryTabPlaythroughNoteFormat,
                [notesTotal]),
          ),
      ],
    );
  }
}

class _PlaythroughGeneralStats extends StatelessWidget {
  const _PlaythroughGeneralStats({
    required this.icon,
    required this.statistic,
    this.overflow,
  });

  final Widget icon;
  final String statistic;
  final TextOverflow? overflow;

  static const double _uniformedIconSize = 20;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        SizedBox(width: _uniformedIconSize, child: icon),
        const SizedBox(width: Dimensions.standardSpacing),
        Expanded(
          child: Text(
            statistic,
            overflow: overflow,
            style: AppTheme.subTitleTextStyle.copyWith(color: AppColors.whiteColor),
          ),
        ),
      ],
    );
  }
}

class _PlaythroughActions extends StatelessWidget {
  const _PlaythroughActions({
    required this.onTapBoardGameDetails,
    required this.onTapPlaythroughs,
  });

  final VoidCallback onTapBoardGameDetails;
  final VoidCallback onTapPlaythroughs;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        IconButton(
          icon: const AppIcon(AppIcons.info),
          onPressed: () => onTapBoardGameDetails(),
        ),
        const Expanded(child: SizedBox.shrink()),
        IconButton(
          icon: const AppIcon(AppIcons.play),
          onPressed: () => onTapPlaythroughs(),
        ),
      ],
    );
  }
}

class _NoPlaythroughsSliver extends StatelessWidget {
  const _NoPlaythroughsSliver();

  @override
  Widget build(BuildContext context) => SliverPadding(
        padding: EdgeInsets.all(Dimensions.doubleStandardSpacing),
        sliver: SliverToBoxAdapter(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              SizedBox(height: Dimensions.emptyPageTitleTopSpacing),
              Center(
                child: Text(
                  AppText.playsPageHistoryTabEmptyTitle,
                  style: TextStyle(fontSize: Dimensions.extraLargeFontSize),
                ),
              ),
              SizedBox(height: Dimensions.doubleStandardSpacing),
              AppIcon(
                AppIcons.play,
                size: Dimensions.emptyPageTitleIconSize,
                color: AppColors.accentColor,
              ),
              SizedBox(height: Dimensions.doubleStandardSpacing),
              Text.rich(
                TextSpan(
                  children: <InlineSpan>[
                    TextSpan(text: AppText.playPageHistoryTabEmptySubtitle),
                  ],
                ),
                textAlign: TextAlign.justify,
                style: TextStyle(fontSize: Dimensions.mediumFontSize),
              ),
              if (getIt.isRegistered<CommunityPlaysStore>())
                CommunityHistoryCard(playsStore: getIt<CommunityPlaysStore>()),
            ],
          ),
        ),
      );
}

class _AppBar extends StatelessWidget {
  const _AppBar({
    required this.selectedTab,
    required this.tabController,
    required this.onTabSelected,
  });

  final PlaysTab selectedTab;
  final TabController tabController;
  final void Function(int tabIndex) onTabSelected;

  @override
  Widget build(BuildContext context) {
    return SliverAppBar(
      pinned: true,
      floating: true,
      forceElevated: true,
      elevation: Dimensions.defaultElevation,
      titleSpacing: Dimensions.standardSpacing,
      foregroundColor: AppColors.accentColor,
      centerTitle: false,
      title: Text(AppText.playsPageTitle, style: AppTheme.titleTextStyle),
      actions: [
        IconButton(
          tooltip: AppText.suggestionsPageTitle,
          icon: const AppIcon(AppIcons.whatToPlay, color: AppColors.accentColor),
          onPressed: () => Navigator.pushNamed(context, GameSuggestionsPage.pageRoute),
        ),
        const NotificationBell(),
      ],
      bottom: PreferredSize(
        preferredSize: const Size.fromHeight(74),
        child: TabBar(
          overlayColor: WidgetStateColor.resolveWith((states) => AppColors.accentColor),
          controller: tabController,
          tabs: <Widget>[
            AppBarBottomTab(
              AppText.playsPageHistoryTabTitle,
              AppIcons.history,
              isSelected: selectedTab == PlaysTab.history,
            ),
            AppBarBottomTab(
              AppText.playsPageStatisticsTabTitle,
              AppIcons.statistics,
              isSelected: selectedTab == PlaysTab.statistics,
            ),
          ],
          onTap: (int tabIndex) => onTabSelected(tabIndex),
        ),
      ),
    );
  }
}

class _HistoryTab extends StatelessWidget {
  const _HistoryTab({
    required this.plays,
    required this.playedGames,
    required this.players,
    required this.firstYear,
    required this.search,
    required this.onSearchChanged,
  });

  final List<BoardGamePlaythrough> plays;
  final List<BoardGameDetails> playedGames;
  final List<Player> players;
  final int? firstYear;
  final PlaySearch search;
  final ValueChanged<PlaySearch> onSearchChanged;

  @override
  Widget build(BuildContext context) {
    if (plays.isEmpty) {
      return const _NoPlaythroughsSliver();
    }

    return Observer(
      builder: (_) {
        final results = search.apply(
          plays,
          expansionNamesOf: (playthroughId) =>
              getIt<ExpansionsService>().expansionNames(playthroughId),
          now: clock.now(),
        );
        return MultiSliver(
          children: [
            SliverToBoxAdapter(
              child: PlaySearchBar(
                search: search,
                onChanged: onSearchChanged,
                numberOfResults: results.length,
                numberOfPlays: plays.length,
                playedGames: playedGames,
                players: players,
                firstYear: firstYear,
              ),
            ),
            _HistoricalPlaythroughSliverList(historicalPlaythroughs: _withDateHeaders(results)),
          ],
        );
      },
    );
  }

  /// Shows the date above the first play of each day.
  List<HistoricalPlaythrough> _withDateHeaders(List<BoardGamePlaythrough> results) {
    final historicalPlaythroughs = <HistoricalPlaythrough>[];
    DateTime? previousDay;
    for (final play in results) {
      final date = play.playthrough.startDate.toLocal();
      final day = DateTime(date.year, date.month, date.day);
      historicalPlaythroughs.add(day == previousDay
          ? HistoricalPlaythrough.withoutDateHeader(boardGamePlaythroughs: play)
          : HistoricalPlaythrough.withDateHeader(playedOn: day, boardGamePlaythroughs: play));
      previousDay = day;
    }

    return historicalPlaythroughs;
  }
}

