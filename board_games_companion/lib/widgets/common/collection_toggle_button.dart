import 'package:flutter/material.dart';

import '../../common/app_colors.dart';
import '../../common/dimensions.dart';
import 'app_icon.dart';

class CollectionToggleButton extends StatelessWidget {
  const CollectionToggleButton({
    required this.icon,
    required this.title,
    required this.isSelected,
    super.key,
  });

  static const double _maxTitleWidth = 84;

  final IconData icon;
  final String title;
  final bool isSelected;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: Dimensions.standardSpacing,
        vertical: Dimensions.halfStandardSpacing,
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          AppIcon(icon),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: _maxTitleWidth),
            child: Text(
              title,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: isSelected ? AppColors.whiteColor : AppColors.deselectedTabIconColor,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
