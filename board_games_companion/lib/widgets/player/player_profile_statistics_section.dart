import 'dart:math';

import 'package:flutter/material.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:sprintf/sprintf.dart';

import '../../common/app_colors.dart';
import '../../common/app_styles.dart';
import '../../common/app_text.dart';
import '../../common/app_theme.dart';
import '../../common/dimensions.dart';
import '../../extensions/date_time_extensions.dart';
import '../../extensions/int_extensions.dart';
import '../../models/player_profile_statistics.dart';
import '../common/section_header.dart';
import '../common/stats/vertical_statistics_item.dart';
import 'player_image.dart';

/// All-time statistics shown at the bottom of a player's page.
class PlayerProfileStatisticsSection extends StatelessWidget {
  const PlayerProfileStatisticsSection({
    required this.statistics,
    super.key,
  });

  static const int _maxNumberOfGamesToDisplay = 10;

  /// Null when the player hasn't finished any game yet.
  final PlayerProfileStatistics? statistics;

  @override
  Widget build(BuildContext context) {
    final statistics = this.statistics;
    if (statistics == null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionHeader.title(title: AppText.playerStatsOverallSectionTitle),
          const Padding(
            padding: EdgeInsets.all(Dimensions.standardSpacing),
            child: Text(AppText.playerStatsNoPlays),
          ),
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
        SectionHeader.title(title: AppText.playerStatsOverallSectionTitle),
        _OverallStatistics(statistics: statistics),
        if (statistics.competitiveRecord.hasPlays || statistics.coopRecord.hasPlays) ...[
          SectionHeader.title(title: AppText.playerStatsWinRateSectionTitle),
          _Section(
            children: [
              if (statistics.competitiveRecord.hasPlays)
                _WinRate(
                  title: AppText.playerStatsCompetitive,
                  record: statistics.competitiveRecord,
                ),
              if (statistics.coopRecord.hasPlays)
                _WinRate(title: AppText.playerStatsCoop, record: statistics.coopRecord),
            ],
          ),
        ],
        if (rivalryRecords.isNotEmpty) ...[
          SectionHeader.title(title: AppText.playerStatsRivalrySectionTitle),
          _Section(
            children: [
              for (final entry in rivalryRecords.entries)
                _HeadToHead(record: entry.value, label: entry.key),
            ],
          ),
        ],
        if (statistics.headToHeadRecords.isNotEmpty) ...[
          SectionHeader.title(title: AppText.playerStatsHeadToHeadSectionTitle),
          _Section(
            children: [
              for (final record in statistics.headToHeadRecords) _HeadToHead(record: record),
            ],
          ),
        ],
        if (statistics.games.isNotEmpty) ...[
          SectionHeader.title(title: AppText.playerStatsGamesSectionTitle),
          _Section(
            children: [
              for (final game in statistics.games.take(_maxNumberOfGamesToDisplay))
                _Game(game: game),
            ],
          ),
        ],
        SectionHeader.title(title: AppText.playerStatsPlaysPerMonthSectionTitle),
        _PlaysPerMonth(playsPerMonth: statistics.playsPerMonth),
        SectionHeader.title(title: AppText.playerStatsPlaysPerYearSectionTitle),
        _Section(
          children: [
            for (final year in statistics.playsPerYear)
              _ValueRow(title: '${year.start.year}', value: _formatPlays(year.plays)),
          ],
        ),
      ],
    );
  }
}

String _formatPlays(int plays) => sprintf(
      plays == 1 ? AppText.playerStatsPlaysSingularFormat : AppText.playerStatsPlaysPluralFormat,
      [plays],
    );

String _formatWinRate(WinRecord record) =>
    sprintf(AppText.playerStatsWinRateFormat, [(record.winRate * 100).round()]);

class _Section extends StatelessWidget {
  const _Section({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.all(Dimensions.standardSpacing),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final child in children)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: Dimensions.halfStandardSpacing),
                child: child,
              ),
          ],
        ),
      );
}

class _OverallStatistics extends StatelessWidget {
  const _OverallStatistics({required this.statistics});

  static const double _iconSize = 28;

  final PlayerProfileStatistics statistics;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.all(Dimensions.standardSpacing),
        child: Wrap(
          alignment: WrapAlignment.spaceAround,
          spacing: Dimensions.doubleStandardSpacing,
          runSpacing: Dimensions.doubleStandardSpacing,
          children: [
            VerticalStatisticsItem.withMaterialIcon(
              icon: Icons.casino,
              iconColor: AppColors.playedGamesStatColor,
              iconSize: _iconSize,
              text: '${statistics.totalPlays}',
              subtitle: AppText.playerStatsTotalPlays,
            ),
            VerticalStatisticsItem.withMaterialIcon(
              icon: Icons.grid_on,
              iconColor: AppColors.averagePlayerCountStatColor,
              iconSize: _iconSize,
              text: '${statistics.differentGamesPlayed}',
              subtitle: AppText.playerStatsDifferentGames,
            ),
            VerticalStatisticsItem.withMaterialIcon(
              icon: Icons.timelapse,
              iconColor: AppColors.totalPlaytimeStatColor,
              iconSize: _iconSize,
              text: statistics.totalPlaytimeInSeconds.toPlaytimeDuration(showSeconds: false),
              subtitle: AppText.playerStatsTotalPlaytime,
            ),
            VerticalStatisticsItem.withFontAwesomeIcon(
              icon: FontAwesomeIcons.calendar,
              iconColor: AppColors.averagePlaytimeStatColor,
              iconSize: _iconSize,
              text: statistics.lastTimePlayed.toDaysAgo(),
              subtitle: AppText.playerStatsLastPlayed,
            ),
          ],
        ),
      );
}

class _WinRate extends StatelessWidget {
  const _WinRate({
    required this.title,
    required this.record,
  });

  final String title;
  final WinRecord record;

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _ValueRow(
            title: title,
            value: _formatWinRate(record),
            subtitle: sprintf(AppText.playerStatsWinsOutOfFormat, [record.wins, record.plays]),
          ),
          const SizedBox(height: Dimensions.halfStandardSpacing),
          ClipRRect(
            borderRadius: BorderRadius.circular(AppStyles.defaultCornerRadius),
            child: LinearProgressIndicator(
              value: record.winRate,
              minHeight: Dimensions.standardSpacing,
              color: AppColors.accentColor,
              backgroundColor: AppColors.primaryColor,
            ),
          ),
        ],
      );
}

class _HeadToHead extends StatelessWidget {
  const _HeadToHead({
    required this.record,
    this.label,
  });

  static const Size _avatarSize = Size(40, 40);

  final HeadToHeadRecord record;
  final String? label;

  @override
  Widget build(BuildContext context) {
    final opponentName = record.opponent.name ?? '';
    final result = record.ties == 0
        ? sprintf(AppText.playerStatsHeadToHeadFormat, [record.wins, record.losses])
        : sprintf(
            AppText.playerStatsHeadToHeadWithTiesFormat,
            [record.wins, record.losses, record.ties],
          );

    return Row(
      children: [
        SizedBox.fromSize(
          size: _avatarSize,
          child: PlayerImage(
            imageUri: record.opponent.avatarImageUri,
            avatarImageSize: _avatarSize,
          ),
        ),
        const SizedBox(width: Dimensions.standardSpacing),
        Expanded(
          child: _ValueRow(
            title: label == null ? opponentName : '$label: $opponentName',
            subtitle: sprintf(
              AppText.playerStatsPlaysTogetherFormat,
              [_formatPlays(record.sharedPlays)],
            ),
            value: record.competitivePlays == 0 ? '' : result,
          ),
        ),
      ],
    );
  }
}

class _Game extends StatelessWidget {
  const _Game({required this.game});

  final PlayerGameStatistics game;

  @override
  Widget build(BuildContext context) => _ValueRow(
        title: game.boardGame.name,
        subtitle: _formatPlays(game.totalPlays),
        value: game.record.hasPlays ? _formatWinRate(game.record) : '',
      );
}

class _ValueRow extends StatelessWidget {
  const _ValueRow({
    required this.title,
    required this.value,
    this.subtitle,
  });

  final String title;
  final String value;
  final String? subtitle;

  @override
  Widget build(BuildContext context) => Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: AppTheme.theme.textTheme.bodyLarge),
                if (subtitle != null)
                  Text(subtitle!, style: AppTheme.theme.textTheme.titleMedium),
              ],
            ),
          ),
          const SizedBox(width: Dimensions.standardSpacing),
          Text(value, style: AppTheme.theme.textTheme.displaySmall),
        ],
      );
}

class _PlaysPerMonth extends StatelessWidget {
  const _PlaysPerMonth({required this.playsPerMonth});

  static const double _maxBarHeight = 80;

  final List<PeriodPlays> playsPerMonth;

  @override
  Widget build(BuildContext context) {
    final highestNumberOfPlays = playsPerMonth.map((month) => month.plays).reduce(max);

    return Padding(
      padding: const EdgeInsets.all(Dimensions.standardSpacing),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          for (final month in playsPerMonth)
            Expanded(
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
        ],
      ),
    );
  }
}
