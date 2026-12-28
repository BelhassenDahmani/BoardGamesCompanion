import 'package:flutter/material.dart';

import '../../common/app_icons.dart';
import '../../common/app_theme.dart';
import '../../common/dimensions.dart';
import 'app_icon.dart';

class InfoPanel extends StatelessWidget {
  const InfoPanel({
    required this.text,
    this.icon = const AppIcon(AppIcons.info, size: Dimensions.smallButtonIconSize),
    super.key,
  });

  final String text;
  final Widget icon;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        icon,
        const SizedBox(width: Dimensions.standardSpacing),
        Expanded(
          child: Text(
            text,
            style: AppTheme.theme.textTheme.titleMedium,
          ),
        ),
      ],
    );
  }
}
