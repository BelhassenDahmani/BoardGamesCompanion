import 'package:flutter/material.dart';

import '../../common/app_colors.dart';
import '../../common/dimensions.dart';
import 'app_icon.dart';

class DefaultIcon extends StatelessWidget {
  const DefaultIcon(
    IconData icon, {
    Color color = AppColors.onAccentColor,
    super.key,
  })  : _icon = icon,
        _color = color;

  final IconData _icon;
  final Color _color;

  @override
  Widget build(BuildContext context) {
    return AppIcon(
      _icon,
      color: _color,
      size: Dimensions.defaultButtonIconSize,
    );
  }
}
