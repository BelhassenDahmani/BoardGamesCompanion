import 'package:flutter/material.dart';

import '../../common/app_colors.dart';
import '../../common/app_styles.dart';
import '../../common/app_theme.dart';
import '../../common/dimensions.dart';

/// A bordered panel with a golden title and an optional counter next to it.
class StatisticsCard extends StatelessWidget {
  const StatisticsCard({
    required this.title,
    required this.children,
    this.count,
    super.key,
  });

  final String title;
  final int? count;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.symmetric(
          horizontal: Dimensions.standardSpacing,
          vertical: Dimensions.standardSpacing,
        ),
        padding: const EdgeInsets.all(Dimensions.oneAndHalfStandardSpacing),
        decoration: BoxDecoration(
          color: AppColors.primaryColor,
          borderRadius: BorderRadius.circular(AppStyles.panelContainerCornerRadius),
          border: Border.all(color: AppColors.lineColor),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            StatisticsTitle(title: title, count: count),
            const SizedBox(height: Dimensions.standardSpacing),
            ...children,
          ],
        ),
      );
}

class StatisticsTitle extends StatelessWidget {
  const StatisticsTitle({
    required this.title,
    this.count,
    super.key,
  });

  final String title;
  final int? count;

  @override
  Widget build(BuildContext context) => Row(
        children: [
          Flexible(child: Text(title, style: AppTheme.titleTextStyle)),
          if (count != null) ...[
            const SizedBox(width: Dimensions.standardSpacing),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: Dimensions.standardSpacing),
              decoration: BoxDecoration(
                color: AppColors.accentColor,
                borderRadius: BorderRadius.circular(Dimensions.trippleStandardSpacing),
              ),
              child: Text(
                '$count',
                style: const TextStyle(
                  color: AppColors.onAccentColor,
                  fontSize: Dimensions.smallFontSize,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ],
      );
}
