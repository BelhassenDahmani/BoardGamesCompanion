import 'dart:math';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:sprintf/sprintf.dart';

import '../../common/app_colors.dart';
import '../../common/app_styles.dart';
import '../../common/app_text.dart';
import '../../common/app_theme.dart';
import '../../common/dimensions.dart';
import '../../extensions/int_extensions.dart';
import '../../models/hive/player.dart';
import '../../models/player_profile_statistics.dart';
import '../../utilities/period_review_calculator.dart';
import '../../widgets/board_games/board_game_tile.dart';
import '../../widgets/player_statistics/player_statistics_row.dart';
import '../../widgets/player_statistics/statistics_card.dart';

/// The picture itself. It has a background of its own, as it gets shared without the page.
class PeriodReviewCard extends StatelessWidget {
  const PeriodReviewCard({
    required this.title,
    required this.player,
    required this.review,
    required this.previousReview,
    required this.previousYear,
    required this.statistics,
    super.key,
  });

  static const int _numberOfTopGames = 3;
  static const int _numberOfPlayers = 3;
  static const int _numberOfNames = 3;
  static const double _gameImageSize = 96;
  static const double _barsHeight = 70;

  static final DateFormat _dayFormat = DateFormat('d MMMM y');

  final String title;

  /// Null for everyone.
  final Player? player;
  final PeriodReview review;

  /// Set together with [previousYear], null when nothing was played back then.
  final PeriodReview? previousReview;
  final int? previousYear;
  final PlayerProfileStatistics? statistics;

  @override
  Widget build(BuildContext context) => ColoredBox(
        color: AppColors.pageBackgroundColor,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SizedBox(height: Dimensions.doubleStandardSpacing),
            const Center(child: Image(image: AssetImage('assets/icons/eagle.png'), height: 110)),
            Text(
              title,
              textAlign: TextAlign.center,
              style: AppTheme.titleTextStyle.copyWith(fontSize: 34),
            ),
            Text(
              player?.name ?? AppText.reviewEveryone,
              textAlign: TextAlign.center,
              style: AppTheme.theme.textTheme.displaySmall,
            ),
            const SizedBox(height: Dimensions.standardSpacing),
            _numbers(),
            if (_bars.length > 1) _barChart(),
            if (review.topGames.isNotEmpty) _topGames(),
            StatisticsCard(title: AppText.reviewHighlights, children: _highlights()),
            const Padding(
              padding: EdgeInsets.all(Dimensions.doubleStandardSpacing),
              child: Text(
                AppText.appTitle,
                textAlign: TextAlign.center,
                style: AppTheme.titleTextStyle,
              ),
            ),
          ],
        ),
      );

  Widget _numbers() {
    final record = statistics == null
        ? null
        : WinRecord(
            wins: statistics!.totalWins,
            plays: statistics!.competitiveRecord.plays + statistics!.coopRecord.plays,
          );
    final previous = previousReview;
    final tiles = [
      _Number(
        value: '${review.totalPlays}',
        label: AppText.playersRankingPlays,
        previous: _previous(previous == null ? null : '${previous.totalPlays}'),
      ),
      _Number(
        value: _formatDuration(review.playtime),
        label: AppText.playersRankingPlaytime,
        previous: _previous(previous == null ? null : _formatDuration(previous.playtime)),
      ),
      _Number(
        value: '${review.differentGames}',
        label: AppText.playersRankingDifferentGames,
        previous: _previous(previous == null ? null : '${previous.differentGames}'),
      ),
      _Number(value: '${review.newGames.length}', label: AppText.reviewNewGames),
      if (record != null && record.hasPlays) ...[
        _Number(value: formatWinRate(record), label: formatWinsOutOf(record)),
        _Number(value: '${review.longestWinStreak}', label: AppText.reviewWinStreak),
      ] else ...[
        _Number(value: '${review.daysWithPlays}', label: AppText.reviewDays),
        _Number(value: '${review.companions.length}', label: AppText.reviewPlayers),
      ],
    ];

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: Dimensions.standardSpacing),
      child: Column(
        children: [
          for (var row = 0; row < tiles.length; row += 2)
            Padding(
              padding: const EdgeInsets.only(bottom: Dimensions.standardSpacing),
              child: IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(child: tiles[row]),
                    const SizedBox(width: Dimensions.standardSpacing),
                    Expanded(child: tiles[row + 1]),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  String? _previous(String? value) => previousYear == null || value == null
      ? null
      : sprintf(AppText.reviewPreviousFormat, [previousYear, value]);

  /// Months within a year, years otherwise.
  Map<String, int> get _bars {
    if (review.playsByYear.length == 1) {
      final year = review.playsByYear.keys.single;
      final isOneMonth = review.playsByMonth.where((plays) => plays > 0).length == 1;
      return isOneMonth
          ? const {}
          : {
              for (var month = 1; month <= DateTime.monthsPerYear; month++)
                DateFormat('MMM').format(DateTime(year, month)): review.playsByMonth[month - 1],
            };
    }

    final years = review.playsByYear.keys.toList()..sort();
    return {
      for (var year = years.first; year <= years.last; year++)
        '$year': review.playsByYear[year] ?? 0,
    };
  }

  Widget _barChart() {
    final bars = _bars;
    final highest = bars.values.reduce(max);
    return StatisticsCard(
      title: AppText.playersRankingPlays,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            for (final bar in bars.entries)
              Expanded(
                child: Column(
                  children: [
                    Text(
                      bar.value == 0 ? '' : '${bar.value}',
                      style: AppTheme.theme.textTheme.titleSmall,
                    ),
                    Container(
                      height: max(2, _barsHeight * bar.value / highest).toDouble(),
                      margin: const EdgeInsets.symmetric(horizontal: 3, vertical: 4),
                      decoration: BoxDecoration(
                        color:
                            bar.value == highest ? AppColors.accentColorLight : AppColors.accentColor,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                    FittedBox(
                      child: Text(bar.key, style: AppTheme.theme.textTheme.titleSmall),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ],
    );
  }

  Widget _topGames() => StatisticsCard(
        title: AppText.playerGamesSortByPlays,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final game in review.topGames.take(_numberOfTopGames))
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: Column(
                      children: [
                        SizedBox.square(
                          dimension: _gameImageSize,
                          child: BoardGameTile(
                            id: game.boardGame.id,
                            imageUrl: game.boardGame.thumbnailUrl ?? '',
                            heroTag: 'review',
                          ),
                        ),
                        const SizedBox(height: Dimensions.halfStandardSpacing),
                        Text(
                          game.boardGame.name,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.center,
                          style: AppTheme.theme.textTheme.bodyMedium,
                        ),
                        Text(
                          formatPlays(game.plays),
                          style: AppTheme.theme.textTheme.titleMedium,
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ],
      );

  List<Widget> _highlights() {
    final rival = statistics?.rival;
    final nemesis = statistics?.nemesis;
    final longestPlay = review.longestPlay;
    return [
      if (player == null)
        for (final (index, champion) in review.champions.take(_numberOfPlayers).indexed)
          PlayerStatisticsRow(
            leading: PlayerStatisticsAvatar(player: champion.player),
            title: '${index + 1}. ${champion.player.name ?? ''}',
            value: sprintf(
              champion.count == 1 ? AppText.reviewWinFormat : AppText.reviewWinsFormat,
              [champion.count],
            ),
          )
      else
        for (final companion in review.companions.take(_numberOfPlayers))
          PlayerStatisticsRow(
            leading: PlayerStatisticsAvatar(player: companion.player),
            title: sprintf(AppText.playerPlaysWithFormat, [companion.player.name ?? '']),
            value: formatPlays(companion.count),
          ),
      if (rival != null)
        PlayerStatisticsRow(
          title: AppText.playerStatsRival,
          subtitle: rival.opponent.name,
          value: formatHeadToHead(rival),
        ),
      if (nemesis != null)
        PlayerStatisticsRow(
          title: AppText.playerStatsNemesis,
          subtitle: nemesis.opponent.name,
          value: formatHeadToHead(nemesis),
        ),
      if (review.beatenRecords.isNotEmpty)
        PlayerStatisticsRow(
          title: AppText.reviewRecords,
          subtitle: _names(review.beatenRecords.map((game) => game.name).toList()),
          value: '${review.beatenRecords.length}',
        ),
      if (review.newGames.isNotEmpty)
        PlayerStatisticsRow(
          title: AppText.reviewDiscovered,
          subtitle: _names(review.newGames.map((game) => game.name).toList()),
          value: '${review.newGames.length}',
        ),
      PlayerStatisticsRow(
        title: AppText.reviewBusiestDay,
        subtitle: _dayFormat.format(review.busiestDay.day),
        value: formatPlays(review.busiestDay.plays),
      ),
      if (longestPlay.duration > Duration.zero)
        PlayerStatisticsRow(
          title: AppText.reviewLongestPlay,
          subtitle: longestPlay.boardGame?.name,
          value: _formatDuration(longestPlay.duration),
          hasSeparator: false,
        ),
    ];
  }

  String _names(List<String> names) => names.length <= _numberOfNames
      ? names.join(', ')
      : sprintf(
          AppText.reviewAndMoreFormat,
          [names.take(_numberOfNames).join(', '), names.length - _numberOfNames],
        );

  String _formatDuration(Duration duration) =>
      duration.inSeconds.toPlaytimeDuration(showSeconds: false);
}

class _Number extends StatelessWidget {
  const _Number({
    required this.value,
    required this.label,
    this.previous,
  });

  final String value;
  final String label;
  final String? previous;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(Dimensions.oneAndHalfStandardSpacing),
        decoration: BoxDecoration(
          color: AppColors.primaryColor,
          borderRadius: BorderRadius.circular(AppStyles.panelContainerCornerRadius),
          border: Border.all(color: AppColors.lineColor),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            FittedBox(
              child: Text(
                value,
                style: AppTheme.theme.textTheme.displayLarge?.copyWith(
                  color: AppColors.accentColorLight,
                  fontSize: Dimensions.doubleExtraLargeFontSize,
                ),
              ),
            ),
            Text(label, textAlign: TextAlign.center, style: AppTheme.theme.textTheme.bodyMedium),
            if (previous != null)
              Text(
                previous!,
                textAlign: TextAlign.center,
                style: AppTheme.theme.textTheme.titleSmall,
              ),
          ],
        ),
      );
}
