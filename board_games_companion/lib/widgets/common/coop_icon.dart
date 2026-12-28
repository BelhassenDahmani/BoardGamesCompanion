import 'package:flutter/material.dart';

import '../../common/app_colors.dart';
import '../../common/app_icons.dart';
import '../../common/app_text.dart';
import 'app_icon.dart';

/// Marks what is played together against the game.
class CoopIcon extends StatelessWidget {
  const CoopIcon({this.size = _defaultSize, this.color = AppColors.accentColor, super.key});

  static const double _defaultSize = 18;

  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) => AppIcon(
        AppIcons.coop,
        size: size,
        color: color,
        semanticLabel: AppText.coopSemanticLabel,
      );
}
