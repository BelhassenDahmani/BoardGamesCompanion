import 'package:flutter/material.dart';

import '../../common/app_colors.dart';
import '../../common/app_styles.dart';
import '../../common/app_theme.dart';
import '../../common/dimensions.dart';

/// A search box that is always visible at the top of a list.
class BgcSearchField extends StatelessWidget {
  const BgcSearchField({
    required this.controller,
    required this.hintText,
    required this.onChanged,
    super.key,
  });

  final TextEditingController controller;
  final String hintText;
  final ValueChanged<String> onChanged;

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
            prefixIcon: const Icon(Icons.search, color: AppColors.accentColor),
            suffixIcon: controller.text.isEmpty
                ? null
                : IconButton(
                    icon: const Icon(Icons.clear, color: AppColors.accentColor),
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

/// Whether [text] contains every word of the [query], in any order.
bool matchesSearchQuery(String? text, String query) {
  final lowercasedText = (text ?? '').toLowerCase();
  return query
      .toLowerCase()
      .split(' ')
      .where((word) => word.isNotEmpty)
      .every((word) => lowercasedText.contains(word));
}
