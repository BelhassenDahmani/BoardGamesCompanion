import 'package:flutter/material.dart';

import '../../common/app_colors.dart';
import '../../common/app_icons.dart';
import '../../common/app_styles.dart';
import '../../common/app_theme.dart';
import '../../common/dimensions.dart';
import 'app_icon.dart';

/// A search box that is always visible at the top of a list.
class BgcSearchField extends StatelessWidget {
  const BgcSearchField({
    required this.controller,
    required this.hintText,
    required this.onChanged,
    this.icon = AppIcons.search,
    super.key,
  });

  final TextEditingController controller;
  final String hintText;
  final ValueChanged<String> onChanged;
  final IconData icon;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.all(Dimensions.standardSpacing),
        child: TextField(
          controller: controller,
          onChanged: (query) => onChanged(query),
          onTapOutside: (_) => FocusManager.instance.primaryFocus?.unfocus(),
          style: AppTheme.theme.textTheme.bodyLarge,
          textInputAction: TextInputAction.search,
          decoration: InputDecoration(
            isDense: true,
            filled: true,
            fillColor: AppColors.primaryColor,
            hintText: hintText,
            prefixIcon: AppIcon(icon, color: AppColors.accentColor),
            suffixIcon: controller.text.isEmpty
                ? null
                : IconButton(
                    icon: const AppIcon(AppIcons.close, color: AppColors.accentColor),
                    onPressed: () {
                      controller.clear();
                      onChanged('');
                    },
                  ),
            border: const OutlineInputBorder(
              borderRadius: BorderRadius.all(Radius.circular(AppStyles.defaultCornerRadius)),
              borderSide: BorderSide.none,
            ),
            enabledBorder: const OutlineInputBorder(
              borderRadius: BorderRadius.all(Radius.circular(AppStyles.defaultCornerRadius)),
              borderSide: BorderSide.none,
            ),
          ),
        ),
      );
}
