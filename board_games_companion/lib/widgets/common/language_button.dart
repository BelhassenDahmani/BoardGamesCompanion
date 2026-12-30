import 'package:flutter/material.dart';
import 'package:flutter_mobx/flutter_mobx.dart';

import '../../common/app_colors.dart';
import '../../common/app_language.dart';
import '../../common/app_theme.dart';
import '../../common/dimensions.dart';

/// Shows both languages, the current one is marked.
class LanguageButton extends StatelessWidget {
  const LanguageButton({super.key});

  static const double _height = 32;

  @override
  Widget build(BuildContext context) => Observer(
        builder: (_) => Material(
          color: AppColors.primaryColorLight,
          borderRadius: AppTheme.defaultBorderRadius,
          clipBehavior: Clip.antiAlias,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final language in AppLanguage.values)
                Semantics(
                  button: true,
                  selected: language == appLanguage,
                  label: language.title,
                  excludeSemantics: true,
                  child: InkWell(
                    onTap: () => changeLanguage(language),
                    child: Container(
                      height: _height,
                      alignment: Alignment.center,
                      padding: const EdgeInsets.symmetric(horizontal: Dimensions.standardSpacing),
                      color: language == appLanguage ? AppColors.accentColor : null,
                      child: Text(
                        language.code,
                        style: AppTheme.theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.bold,
                          color: language == appLanguage
                              ? AppColors.onAccentColor
                              : AppColors.defaultTextColor,
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      );
}
