import 'package:flutter/material.dart';
import 'package:sprintf/sprintf.dart';

import '../../common/app_colors.dart';
import '../../common/app_icons.dart';
import '../../common/app_text.dart';
import '../../common/app_theme.dart';
import '../../common/dimensions.dart';
import '../../models/hive/player.dart';
import '../../models/player_profile_statistics.dart';
import '../common/app_icon.dart';
import '../common/coop_icon.dart';
import '../player/player_image.dart';

/// A row with a title and a value. Shows a chevron when it can be tapped.
class PlayerStatisticsRow extends StatelessWidget {
  const PlayerStatisticsRow({
    required this.title,
    this.value = '',
    this.valueColor,
    this.subtitle,
    this.footer,
    this.leading,
    this.onTap,
    this.hasSeparator = true,
    this.isCoop = false,
    super.key,
  });

  static const double _maxValueWidth = 150;

  final String title;
  final String value;
  final Color? valueColor;
  final String? subtitle;

  /// Below the subtitle.
  final Widget? footer;
  final Widget? leading;
  final VoidCallback? onTap;
  final bool hasSeparator;

  /// Shows the icon of cooperative games behind the title.
  final bool isCoop;

  @override
  Widget build(BuildContext context) => Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: Dimensions.standardSpacing),
            decoration: hasSeparator
                ? const BoxDecoration(
                    border: Border(bottom: BorderSide(color: AppColors.rowLineColor)),
                  )
                : null,
            child: Row(
              children: [
                if (leading != null) ...[
                  leading!,
                  const SizedBox(width: Dimensions.standardSpacing),
                ],
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (isCoop)
                        Row(
                          children: [
                            Flexible(
                              child: Text(title, style: AppTheme.theme.textTheme.bodyLarge),
                            ),
                            const SizedBox(width: Dimensions.standardSpacing),
                            const CoopIcon(),
                          ],
                        )
                      else
                        Text(title, style: AppTheme.theme.textTheme.bodyLarge),
                      if (subtitle != null)
                        Text(subtitle!, style: AppTheme.theme.textTheme.titleMedium),
                      if (footer != null) footer!,
                    ],
                  ),
                ),
                const SizedBox(width: Dimensions.standardSpacing),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: _maxValueWidth),
                  child: Text(
                    value,
                    textAlign: TextAlign.end,
                    style: AppTheme.theme.textTheme.displaySmall?.copyWith(color: valueColor),
                  ),
                ),
                if (onTap != null) const AppIcon(AppIcons.next, color: AppColors.accentColor),
              ],
            ),
          ),
        ),
      );
}

class PlayerStatisticsAvatar extends StatelessWidget {
  const PlayerStatisticsAvatar({
    required this.player,
    this.size = 40,
    super.key,
  });

  final Player player;
  final double size;

  @override
  Widget build(BuildContext context) => SizedBox.square(
        dimension: size,
        child: PlayerImage(
          imageUri: player.avatarImageUri,
          avatarImageSize: Size.square(size),
        ),
      );
}

String formatPlays(int plays) => sprintf(
      plays == 1 ? AppText.playerStatsPlaysSingularFormat : AppText.playerStatsPlaysPluralFormat,
      [plays],
    );

String formatWinRate(WinRecord record) =>
    sprintf(AppText.playerStatsWinRateFormat, [(record.winRate * 100).round()]);

String formatWinsOutOf(WinRecord record) =>
    sprintf(AppText.playerStatsWinsOutOfFormat, [record.wins, record.plays]);

/// Empty when the players never competed against each other.
String formatHeadToHead(HeadToHeadRecord record) {
  if (record.competitivePlays == 0) {
    return '';
  }

  return record.ties == 0
      ? sprintf(AppText.playerStatsHeadToHeadFormat, [record.wins, record.losses])
      : sprintf(
          AppText.playerStatsHeadToHeadWithTiesFormat,
          [record.wins, record.losses, record.ties],
        );
}
