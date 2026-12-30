import 'dart:math';

import 'package:flutter/material.dart';
import 'package:sprintf/sprintf.dart';

import '../../common/app_colors.dart';
import '../../common/app_icons.dart';
import '../../common/app_styles.dart';
import '../../common/app_text.dart';
import '../../common/app_theme.dart';
import '../../common/dimensions.dart';
import '../../extensions/date_time_extensions.dart';
import '../../extensions/int_extensions.dart';
import '../../models/hive/player.dart';
import '../../models/navigation/player_statistics_page_arguments.dart';
import '../../models/play_stats_filter.dart';
import '../../models/player_profile_statistics.dart';
import '../../pages/player_statistics/player_games_page.dart';
import '../../pages/player_statistics/player_plays_page.dart';
import '../../pages/player_statistics/player_statistics_view_model.dart';
import '../../pages/player_statistics/players_comparison_page.dart';
import '../board_games/games_sliver.dart';
import '../common/default_icon.dart';
import '../common/elevated_icon_button.dart';
import '../common/stats/vertical_statistics_item.dart';
import '../player_statistics/player_statistics_row.dart';
import '../player_statistics/statistics_card.dart';

/// The statistics are spread over tabs, as they are too long for one.
enum PlayerStatisticsPart {
  overview,
  games,
  rivals,
  activity;

  String get title => switch (this) {
        PlayerStatisticsPart.overview => AppText.playerTabStats,
        PlayerStatisticsPart.games => AppText.playerTabGames,
        PlayerStatisticsPart.rivals => AppText.playerTabRivals,
        PlayerStatisticsPart.activity => AppText.playerTabActivity,
      };
}

/// All-time statistics of a player. Tapping on any of them shows the
/// games or the plays behind it.
class PlayerProfileStatisticsSection extends StatelessWidget {
  const PlayerProfileStatisticsSection({
    required this.player,
    required this.statistics,
    this.opponent,
    this.isElsewhere = false,
    this.source,
    this.part,
    this.filter = const PlayStatsFilter(),
    super.key,
  });

  static const int _maxNumberOfGames = 10;
  static const int _maxNumberOfGamesInTab = 30;

  final Player player;

  /// When set, the statistics cover only the plays that both players took part in.
  final Player? opponent;

  /// The statistics cover the plays that the player logged on BGG without the user of the app.
  final bool isElsewhere;

  /// Where the plays come from, the ones on this phone when null.
  final PlayerStatisticsViewModel? source;

  /// What to show, everything when null.
  final PlayerStatisticsPart? part;

  /// Which plays the statistics cover. Whatever is opened from here covers the same ones.
  final PlayStatsFilter filter;

  /// Null when the player hasn't finished any game yet.
  final PlayerProfileStatistics? statistics;

  @override
  Widget build(BuildContext context) {
    final statistics = this.statistics;
    if (statistics == null) {
      return StatisticsCard(
        title: AppText.playerStatsOverallSectionTitle,
        children: [
          Text(filter.isActive ? AppText.playStatsNoResults : AppText.playerStatsNoPlays),
        ],
      );
    }

    final rivalryRecords = {
      if (statistics.rival != null) AppText.playerStatsRival: statistics.rival!,
      if (statistics.nemesis != null) AppText.playerStatsNemesis: statistics.nemesis!,
      if (statistics.buddy != null) AppText.playerStatsBuddy: statistics.buddy!,
    };

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_shows(PlayerStatisticsPart.overview)) ...[
          StatisticsCard(
            title: AppText.playerStatsOverallSectionTitle,
            children: [
              _OverallStatistics(
                statistics: statistics,
                onPlaysTap: () => _showPlays(context, filter),
                onGamesTap: () => _showGames(context),
              ),
              if (!isElsewhere) ...[
                const SizedBox(height: Dimensions.doubleStandardSpacing),
                Center(
                  child: ElevatedIconButton(
                    icon: const DefaultIcon(AppIcons.compare),
                    title: AppText.playersComparisonPageTitle,
                    onPressed: () => _compare(context, opponent),
                  ),
                ),
              ],
            ],
          ),
          if (statistics.competitiveRecord.hasPlays || statistics.coopRecord.hasPlays)
            StatisticsCard(
              title: AppText.playerStatsWinRateSectionTitle,
              children: [
                if (statistics.competitiveRecord.hasPlays)
                  _WinRate(
                    title: AppText.playerStatsCompetitive,
                    record: statistics.competitiveRecord,
                    onTap: () => _showPlays(
                      context,
                      filter.withPlayType(PlayType.competitive),
                    ),
                  ),
                if (statistics.coopRecord.hasPlays)
                  _WinRate(
                    title: AppText.playerStatsCoop,
                    isCoop: true,
                    record: statistics.coopRecord,
                    onTap: () =>
                        _showPlays(context, filter.withPlayType(PlayType.coop)),
                  ),
                if (statistics.startingRecord.hasPlays)
                  PlayerStatisticsRow(
                    title: AppText.playerStatsWhenStarting,
                    value: formatWinRate(statistics.startingRecord),
                    subtitle: formatWinsOutOf(statistics.startingRecord),
                  ),
              ],
            ),
        ],
        if (_shows(PlayerStatisticsPart.games)) ...[
          if (statistics.games.isNotEmpty)
            StatisticsCard(
              title: AppText.playerStatsGamesSectionTitle,
              children: [
                if (part != null) ...[
                  const Align(alignment: Alignment.centerLeft, child: GamesLayoutMenu()),
                  GamesBox(
                    games: [
                      for (final game in statistics.games.take(_maxNumberOfGamesInTab))
                        GameEntry(
                          id: game.boardGame.id,
                          name: game.boardGame.name,
                          imageUrl: game.boardGame.thumbnailUrl,
                          details: formatPlays(game.totalPlays),
                          value: game.record.hasPlays ? formatWinRate(game.record) : '',
                          onTap: () => _showPlays(
                            context,
                            filter.withBoardGameId(game.boardGame.id),
                          ),
                        ),
                    ],
                  ),
                ] else
                  for (final game in statistics.games.take(_maxNumberOfGames))
                    PlayerStatisticsRow(
                      title: game.boardGame.name,
                      subtitle: formatPlays(game.totalPlays),
                      value: game.record.hasPlays ? formatWinRate(game.record) : '',
                      onTap: () => _showPlays(
                        context,
                        filter.withBoardGameId(game.boardGame.id),
                      ),
                    ),
                PlayerStatisticsRow(
                  title: AppText.playerStatsSeeAllGames,
                  value: '${statistics.games.length}',
                  onTap: () => _showGames(context),
                ),
              ],
            ),
        ],
        if (_shows(PlayerStatisticsPart.rivals)) ...[
          if (rivalryRecords.isNotEmpty)
            StatisticsCard(
              title: AppText.playerStatsRivalrySectionTitle,
              children: [
                for (final entry in rivalryRecords.entries)
                  _HeadToHead(
                    record: entry.value,
                    label: entry.key,
                    onTap: () => _compare(context, entry.value.opponent),
                  ),
              ],
            ),
          if (statistics.headToHeadRecords.isNotEmpty)
            StatisticsCard(
              title: AppText.playerStatsHeadToHeadSectionTitle,
              count: statistics.headToHeadRecords.length,
              children: [
                for (final record in statistics.headToHeadRecords)
                  _HeadToHead(record: record, onTap: () => _compare(context, record.opponent)),
              ],
            ),
          if (part != null && rivalryRecords.isEmpty && statistics.headToHeadRecords.isEmpty)
            StatisticsCard(
              title: AppText.playerStatsRivalrySectionTitle,
              children: [Text(AppText.playerStatsNoRivals)],
            ),
        ],
        if (_shows(PlayerStatisticsPart.activity)) ...[
          StatisticsCard(
            title: AppText.playerStatsPlaysPerMonthSectionTitle,
            children: [
              PlaysPerMonth(
                playsPerMonth: statistics.playsPerMonth,
                onTap: (month) => _showPlays(
                  context,
                  _between(month, DateTime(month.year, month.month + 1, 0)),
                ),
              ),
            ],
          ),
          StatisticsCard(
            title: AppText.playerStatsPlaysPerYearSectionTitle,
            children: [
              for (final year in statistics.playsPerYear)
                PlayerStatisticsRow(
                  title: '${year.start.year}',
                  value: formatPlays(year.plays),
                  onTap: () => _showPlays(
                    context,
                    _between(year.start, DateTime(year.start.year, 12, 31)),
                  ),
                ),
            ],
          ),
        ],
      ],
    );
  }

  bool _shows(PlayerStatisticsPart section) => part == null || part == section;

  PlayStatsFilter _between(DateTime start, DateTime end) => filter.withPeriod(
        PlayStatsPeriod.custom,
        customPeriod: DateTimeRange(start: start, end: end),
      );

  void _showPlays(BuildContext context, PlayStatsFilter filter) => Navigator.pushNamed(
        context,
        PlayerPlaysPage.pageRoute,
        arguments: PlayerPlaysPageArguments(
          player: player,
          opponent: opponent,
          filter: filter,
          isElsewhere: isElsewhere,
          source: source,
        ),
      );

  void _showGames(BuildContext context) => Navigator.pushNamed(
        context,
        PlayerGamesPage.pageRoute,
        arguments: PlayerGamesPageArguments(
          player: player,
          opponent: opponent,
          isElsewhere: isElsewhere,
          source: source,
          filter: filter,
        ),
      );

  void _compare(BuildContext context, Player? otherPlayer) {
    if (isElsewhere) {
      Navigator.pushNamed(
        context,
        PlayerPlaysPage.pageRoute,
        arguments: PlayerPlaysPageArguments(
          player: player,
          opponent: otherPlayer,
          isElsewhere: true,
          source: source,
          filter: filter,
        ),
      );
      return;
    }

    Navigator.pushNamed(
      context,
      PlayersComparisonPage.pageRoute,
      arguments: PlayersComparisonPageArguments(
        player: player,
        opponent: otherPlayer,
        filter: filter,
      ),
    );
  }
}

class _OverallStatistics extends StatelessWidget {
  const _OverallStatistics({
    required this.statistics,
    required this.onPlaysTap,
    required this.onGamesTap,
  });

  static const double _iconSize = 28;

  final PlayerProfileStatistics statistics;
  final VoidCallback onPlaysTap;
  final VoidCallback onGamesTap;

  @override
  Widget build(BuildContext context) => Wrap(
        alignment: WrapAlignment.spaceAround,
        spacing: Dimensions.doubleStandardSpacing,
        runSpacing: Dimensions.doubleStandardSpacing,
        children: [
          InkWell(
            onTap: onPlaysTap,
            child: VerticalStatisticsItem.withIcon(
              icon: AppIcons.play,
              iconColor: AppColors.playedGamesStatColor,
              iconSize: _iconSize,
              text: '${statistics.totalPlays}',
              subtitle: AppText.playerStatsTotalPlays,
            ),
          ),
          InkWell(
            onTap: onGamesTap,
            child: VerticalStatisticsItem.withIcon(
              icon: AppIcons.differentGames,
              iconColor: AppColors.averagePlayerCountStatColor,
              iconSize: _iconSize,
              text: '${statistics.differentGamesPlayed}',
              subtitle: AppText.playerStatsDifferentGames,
            ),
          ),
          InkWell(
            onTap: onGamesTap,
            child: VerticalStatisticsItem.withIcon(
              icon: AppIcons.duration,
              iconColor: AppColors.totalPlaytimeStatColor,
              iconSize: _iconSize,
              text: statistics.totalPlaytimeInSeconds.toPlaytimeDuration(showSeconds: false),
              subtitle: AppText.playerStatsTotalPlaytime,
            ),
          ),
          InkWell(
            onTap: onPlaysTap,
            child: VerticalStatisticsItem.withSmallIcon(
              icon: AppIcons.calendar,
              iconColor: AppColors.averagePlaytimeStatColor,
              iconSize: _iconSize,
              text: statistics.lastTimePlayed.toDaysAgo(),
              subtitle: AppText.playerStatsLastPlayed,
            ),
          ),
        ],
      );
}

class _WinRate extends StatelessWidget {
  const _WinRate({
    required this.title,
    required this.record,
    required this.onTap,
    this.isCoop = false,
  });

  final String title;
  final bool isCoop;
  final WinRecord record;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          PlayerStatisticsRow(
            title: title,
            isCoop: isCoop,
            value: formatWinRate(record),
            subtitle: formatWinsOutOf(record),
            hasSeparator: false,
            onTap: onTap,
          ),
          ClipRRect(
            borderRadius: BorderRadius.circular(AppStyles.defaultCornerRadius),
            child: LinearProgressIndicator(
              value: record.winRate,
              minHeight: Dimensions.standardSpacing,
              color: AppColors.accentColor,
              backgroundColor: AppColors.lineColor,
            ),
          ),
          const SizedBox(height: Dimensions.halfStandardSpacing),
        ],
      );
}

class _HeadToHead extends StatelessWidget {
  const _HeadToHead({
    required this.record,
    required this.onTap,
    this.label,
  });

  final HeadToHeadRecord record;
  final VoidCallback onTap;
  final String? label;

  @override
  Widget build(BuildContext context) {
    final opponentName = record.opponent.name ?? '';
    return PlayerStatisticsRow(
      leading: PlayerStatisticsAvatar(player: record.opponent),
      title: label == null ? opponentName : '$label: $opponentName',
      subtitle:
          sprintf(AppText.playerStatsPlaysTogetherFormat, [formatPlays(record.sharedPlays)]),
      value: formatHeadToHead(record),
      onTap: onTap,
    );
  }
}

/// One bar per month.
class PlaysPerMonth extends StatelessWidget {
  const PlaysPerMonth({
    required this.playsPerMonth,
    required this.onTap,
    super.key,
  });

  static const double _maxBarHeight = 80;

  final List<PeriodPlays> playsPerMonth;
  final ValueChanged<DateTime> onTap;

  @override
  Widget build(BuildContext context) {
    final highestNumberOfPlays = playsPerMonth.map((month) => month.plays).reduce(max);

    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        for (final month in playsPerMonth)
          Expanded(
            child: InkWell(
              onTap: month.plays == 0 ? null : () => onTap(month.start),
              child: Column(
                children: [
                  Text(
                    month.plays == 0 ? '' : '${month.plays}',
                    style: AppTheme.theme.textTheme.titleMedium,
                  ),
                  Container(
                    margin: const EdgeInsets.symmetric(
                      horizontal: Dimensions.quarterStandardSpacing,
                    ),
                    height: highestNumberOfPlays == 0
                        ? 0
                        : _maxBarHeight * month.plays / highestNumberOfPlays,
                    color: AppColors.accentColor,
                  ),
                  const SizedBox(height: Dimensions.halfStandardSpacing),
                  FittedBox(
                    child: Text(
                      month.start.toShortMonth(),
                      style: AppTheme.theme.textTheme.titleSmall,
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}
