import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:sprintf/sprintf.dart';

import '../../common/app_colors.dart';
import '../../common/app_icons.dart';
import '../../common/app_language.dart';
import '../../common/app_text.dart';
import '../../common/app_theme.dart';
import '../../common/dimensions.dart';
import '../../models/hive/board_game_details.dart';
import '../../models/play_stats_filter.dart';
import '../common/app_icon.dart';
import 'search_selection_page.dart';

/// Lets the user narrow down the plays by game, period, type and number of players.
class PlayStatsFilterBar extends StatelessWidget {
  const PlayStatsFilterBar({
    required this.filter,
    required this.playedGames,
    required this.onChanged,
    this.additionalFilters = const [],
    this.firstYear,
    this.hasGameFilter = true,
    this.hasTypeFilter = true,
    this.canClear = true,
    this.isOnlyPeriod = false,
    super.key,
  });

  static DateFormat get _dateFormat => DateFormat('d MMM y');
  static DateFormat get _monthFormat => DateFormat('MMMM');

  final PlayStatsFilter filter;
  final List<BoardGameDetails> playedGames;
  final ValueChanged<PlayStatsFilter> onChanged;
  final List<Widget> additionalFilters;

  /// Year of the first play, all years since then can be picked.
  final int? firstYear;
  final bool hasGameFilter;
  final bool hasTypeFilter;
  final bool canClear;
  final bool isOnlyPeriod;

  /// The period as a title, for example "March 2024".
  static String describePeriod(PlayStatsFilter filter) {
    final year = filter.yearOf(DateTime.now());
    if (year != null) {
      return filter.month == null
          ? '$year'
          : '${_monthFormat.format(DateTime(year, filter.month!))} $year';
    }

    return _periodLabel(filter, filter.period);
  }

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.all(Dimensions.standardSpacing),
        child: Wrap(
          spacing: Dimensions.standardSpacing,
          runSpacing: Dimensions.standardSpacing,
          children: [
            if (hasGameFilter && !isOnlyPeriod)
              InkWell(
              onTap: () => _pickGame(context),
              child: StatsFilterChip(
                label: _gameName ?? AppText.playStatsFilterGame,
                isActive: filter.boardGameId != null,
              ),
            ),
            _periodMenu(context),
            if (_year != null) _monthMenu(_year!),
            if (hasTypeFilter && !isOnlyPeriod)
              StatsFilterMenu<PlayType>(
              value: filter.playType,
              label: _playTypeLabel(filter.playType),
              isActive: filter.playType != PlayType.all,
              icon: filter.playType == PlayType.coop ? AppIcons.coop : AppIcons.dropDown,
              options: {
                for (final playType in PlayType.values) playType: _playTypeLabel(playType),
              },
              onSelected: (playType) => onChanged(filter.withPlayType(playType)),
            ),
            if (!isOnlyPeriod)
              StatsFilterMenu<int>(
              value: filter.numberOfPlayers ?? 0,
              label: _playersLabel(filter.numberOfPlayers ?? 0),
              isActive: filter.numberOfPlayers != null,
              options: {
                for (var players = 0; players <= PlayStatsFilter.maxNumberOfPlayers; players++)
                  players: _playersLabel(players),
              },
              onSelected: (players) =>
                  onChanged(filter.withNumberOfPlayers(players == 0 ? null : players)),
            ),
            ...additionalFilters,
            if (filter.isActive && canClear)
              InkWell(
                onTap: () => onChanged(const PlayStatsFilter()),
                child: StatsFilterChip(
                  label: AppText.playStatsFilterClear,
                  icon: AppIcons.close,
                ),
              ),
          ],
        ),
      );

  int? get _year => filter.yearOf(DateTime.now());

  Widget _periodMenu(BuildContext context) {
    // The two most recent years have options of their own
    final lastListedYear = DateTime.now().year - 2;
    final isListedYear = filter.period == PlayStatsPeriod.custom && _year != null;
    return StatsFilterMenu<(PlayStatsPeriod, int?)>(
      value: (filter.period, isListedYear ? _year : null),
      label: isListedYear ? '$_year' : _periodLabel(filter, filter.period),
      isActive: filter.period != PlayStatsPeriod.allTime,
      options: {
        for (final period in PlayStatsPeriod.values)
          if (period != PlayStatsPeriod.custom) (period, null): _periodLabel(filter, period),
        for (var year = lastListedYear; year >= (firstYear ?? lastListedYear + 1); year--)
          (PlayStatsPeriod.custom, year): '$year',
        (PlayStatsPeriod.custom, null): AppText.playStatsFilterPeriodCustom,
      },
      onSelected: (option) async {
        final (period, year) = option;
        if (year != null) {
          onChanged(filter.withYear(year));
        } else {
          await _pickPeriod(context, period);
        }
      },
    );
  }

  Widget _monthMenu(int year) => StatsFilterMenu<int>(
        value: filter.month ?? 0,
        label: filter.month == null
            ? AppText.playStatsFilterMonthAll
            : _monthFormat.format(DateTime(year, filter.month!)),
        isActive: filter.month != null,
        options: {
          0: AppText.playStatsFilterMonthAll,
          for (var month = 1; month <= DateTime.monthsPerYear; month++)
            month: _monthFormat.format(DateTime(year, month)),
        },
        onSelected: (month) => onChanged(filter.withYear(year, month == 0 ? null : month)),
      );

  String? get _gameName {
    for (final game in playedGames) {
      if (game.id == filter.boardGameId) {
        return game.name;
      }
    }

    return null;
  }

  Future<void> _pickGame(BuildContext context) async {
    final game = await Navigator.push<BoardGameDetails>(
      context,
      MaterialPageRoute<BoardGameDetails>(
        settings: const RouteSettings(name: SearchSelectionPage.gamesPageRoute),
        builder: (_) => SearchSelectionPage<BoardGameDetails>(
          title: AppText.playStatsFilterGamePageTitle,
          searchHint: AppText.playerGamesSearchHint,
          items: playedGames,
          nameOf: (game) => game.name,
        ),
      ),
    );
    if (game != null) {
      onChanged(filter.withBoardGameId(game.id));
    }
  }

  Future<void> _pickPeriod(BuildContext context, PlayStatsPeriod period) async {
    if (period != PlayStatsPeriod.custom) {
      onChanged(filter.withPeriod(period));
      return;
    }

    final now = DateTime.now();
    final customPeriod = await showDateRangePicker(
      context: context,
      firstDate: DateTime(1970),
      lastDate: now,
      locale: appLanguage.locale,
      initialDateRange: filter.customPeriod == null || filter.customPeriod!.end.isAfter(now)
          ? null
          : filter.customPeriod,
      builder: (context, child) => Theme(
        data: Theme.of(context).copyWith(
          colorScheme: Theme.of(context).colorScheme.copyWith(primary: AppColors.accentColor),
        ),
        child: child!,
      ),
    );
    if (customPeriod != null) {
      onChanged(filter.withPeriod(PlayStatsPeriod.custom, customPeriod: customPeriod));
    }
  }

  static String _periodLabel(PlayStatsFilter filter, PlayStatsPeriod period) => switch (period) {
        PlayStatsPeriod.allTime => AppText.playStatsFilterPeriodAllTime,
        PlayStatsPeriod.last30Days => AppText.playStatsFilterPeriodLast30Days,
        PlayStatsPeriod.last12Months => AppText.playStatsFilterPeriodLast12Months,
        PlayStatsPeriod.thisYear => AppText.playStatsFilterPeriodThisYear,
        PlayStatsPeriod.lastYear => AppText.playStatsFilterPeriodLastYear,
        PlayStatsPeriod.custom => filter.customPeriod == null
            ? AppText.playStatsFilterPeriodCustom
            : '${_dateFormat.format(filter.customPeriod!.start)} - '
                '${_dateFormat.format(filter.customPeriod!.end)}',
      };

  String _playTypeLabel(PlayType playType) => switch (playType) {
        PlayType.all => AppText.playStatsFilterTypeAll,
        PlayType.competitive => AppText.playStatsFilterTypeCompetitive,
        PlayType.coop => AppText.playStatsFilterTypeCoop,
      };

  String _playersLabel(int players) => switch (players) {
        0 => AppText.playStatsFilterPlayersAll,
        1 => AppText.playStatsFilterPlayersSolo,
        PlayStatsFilter.maxNumberOfPlayers =>
          sprintf(AppText.playStatsFilterPlayersOrMoreFormat, [players]),
        _ => sprintf(AppText.playStatsFilterPlayersFormat, [players]),
      };
}

/// A filter that knows whether it leaves anything out.
abstract interface class FilterChoice {
  bool get isActive;
}

class StatsFilterMenu<T> extends StatelessWidget implements FilterChoice {
  const StatsFilterMenu({
    required this.value,
    required this.label,
    required this.options,
    required this.onSelected,
    this.isActive = false,
    this.icon = AppIcons.dropDown,
    super.key,
  });

  final T value;
  final String label;
  final Map<T, String> options;
  final ValueChanged<T> onSelected;
  @override
  final bool isActive;
  final IconData icon;

  @override
  Widget build(BuildContext context) => Theme(
        // The background of the chosen option
        data: Theme.of(context).copyWith(highlightColor: AppColors.primaryColorExtraLight),
        child: _menu(),
      );

  Widget _menu() => PopupMenuButton<T>(
        initialValue: value,
        color: AppColors.primaryColorLight,
        onSelected: (option) => onSelected(option),
        itemBuilder: (_) => [
          for (final option in options.entries)
            PopupMenuItem<T>(
              value: option.key,
              child: Text(
                option.value,
                style: AppTheme.theme.textTheme.bodyLarge?.copyWith(
                  color: option.key == value ? AppColors.accentColorLight : null,
                ),
              ),
            ),
        ],
        child: StatsFilterChip(label: label, isActive: isActive, icon: icon),
      );
}

class StatsFilterChip extends StatelessWidget {
  const StatsFilterChip({
    required this.label,
    this.isActive = false,
    this.icon = AppIcons.dropDown,
    super.key,
  });

  final String label;
  final bool isActive;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final foregroundColor = isActive ? AppColors.accentColorLight : AppColors.defaultTextColor;
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: Dimensions.oneAndHalfStandardSpacing,
        vertical: Dimensions.standardSpacing,
      ),
      decoration: BoxDecoration(
        color: AppColors.primaryColor,
        borderRadius: BorderRadius.circular(Dimensions.trippleStandardSpacing),
        border: Border.all(
          color: isActive ? AppColors.accentColorDark : AppColors.lineColor,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Flexible(
            child: Text(
              label,
              overflow: TextOverflow.ellipsis,
              style: AppTheme.theme.textTheme.bodyMedium?.copyWith(color: foregroundColor),
            ),
          ),
          AppIcon(
            icon,
            size: Dimensions.defaultButtonIconSize,
            color: AppColors.accentColor,
          ),
        ],
      ),
    );
  }
}
