import 'package:flutter/material.dart';

import '../../common/app_icons.dart';

/// Like an [Icon], with a tinted area behind the drawing when the icon has one.
class AppIcon extends StatelessWidget {
  const AppIcon(this.icon, {this.size, this.color, super.key});

  static const double _tintOpacity = 0.25;

  final IconData icon;
  final double? size;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final drawing = Icon(icon, size: size, color: color);
    final tint = AppIcons.tints[icon];
    if (tint == null) {
      return drawing;
    }

    final tintColor = color ?? IconTheme.of(context).color ?? AppIcon._fallbackColor;
    return Stack(
      alignment: Alignment.center,
      children: [
        ExcludeSemantics(
          child: Icon(
            tint,
            size: size,
            color: tintColor.withValues(alpha: tintColor.a * _tintOpacity),
          ),
        ),
        drawing,
      ],
    );
  }

  static const Color _fallbackColor = Colors.white;
}
