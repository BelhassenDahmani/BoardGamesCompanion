import 'package:flutter/material.dart';

import '../../common/app_colors.dart';
import '../../common/app_icons.dart';
import '../../common/app_styles.dart';
import '../../common/app_theme.dart';
import '../../common/dimensions.dart';
import 'app_icon.dart';

/// Something to choose in a menu.
@immutable
class MenuOption<T> {
  const MenuOption({
    required this.value,
    required this.title,
    required this.icon,
    this.subtitle,
    this.isDangerous = false,
  });

  final T value;
  final String title;
  final IconData icon;

  /// What choosing it means.
  final String? subtitle;
  final bool isDangerous;
}

/// The menu of the app. Returns null when the user goes back.
Future<T?> showAppMenu<T>(
  BuildContext context, {
  required String title,
  required List<MenuOption<T>> options,
  Widget? picture,
  Widget? header,
  bool canGoBack = true,
}) =>
    showDialog<T>(
      context: context,
      barrierDismissible: canGoBack,
      builder: (context) => AppDialog(
        title: title,
        picture: picture,
        children: [
          if (header != null) header,
          for (final (index, option) in options.indexed)
            _Option(option: option, hasSeparator: index < options.length - 1),
        ],
      ),
    );

/// A window in the middle of the screen, with a golden title. The [buttons] stay below the rest.
class AppDialog extends StatelessWidget {
  const AppDialog({
    required this.title,
    required this.children,
    this.picture,
    this.buttons = const [],
    super.key,
  });

  final String title;
  final Widget? picture;
  final List<Widget> children;
  final List<Widget> buttons;

  @override
  Widget build(BuildContext context) => Dialog(
        clipBehavior: Clip.antiAlias,
        child: DecoratedBox(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [AppColors.primaryColorExtraLight, AppColors.primaryColor],
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Flexible(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(Dimensions.doubleStandardSpacing),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (picture != null) ...[
                        Center(child: picture),
                        const SizedBox(height: Dimensions.standardSpacing),
                      ],
                      Text(title, textAlign: TextAlign.center, style: AppTheme.titleTextStyle),
                      const _Ornament(),
                      ...children,
                    ],
                  ),
                ),
              ),
              if (buttons.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    Dimensions.doubleStandardSpacing,
                    Dimensions.standardSpacing,
                    Dimensions.doubleStandardSpacing,
                    Dimensions.doubleStandardSpacing,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: buttons,
                  ),
                ),
            ],
          ),
        ),
      );
}

/// A golden line that fades out on both sides of a die.
class _Ornament extends StatelessWidget {
  const _Ornament();

  static const double _dieSize = 18;

  @override
  Widget build(BuildContext context) => const Padding(
        padding: EdgeInsets.symmetric(vertical: Dimensions.standardSpacing),
        child: Row(
          spacing: Dimensions.standardSpacing,
          children: [
            Expanded(child: _Line(colors: [Colors.transparent, AppColors.accentColor])),
            AppIcon(AppIcons.play, size: _dieSize, color: AppColors.accentColor),
            Expanded(child: _Line(colors: [AppColors.accentColor, Colors.transparent])),
          ],
        ),
      );
}

class _Line extends StatelessWidget {
  const _Line({required this.colors});

  final List<Color> colors;

  @override
  Widget build(BuildContext context) => SizedBox(
        height: 1,
        child: DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(colors: colors))),
      );
}

class _Option<T> extends StatelessWidget {
  const _Option({required this.option, required this.hasSeparator});

  static const double _iconSize = 22;

  final MenuOption<T> option;
  final bool hasSeparator;

  @override
  Widget build(BuildContext context) {
    final color = option.isDangerous ? AppColors.redColor : AppColors.accentColor;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(AppStyles.defaultCornerRadius),
        onTap: () => Navigator.pop(context, option.value),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: Dimensions.oneAndHalfStandardSpacing),
          decoration: hasSeparator
              ? const BoxDecoration(border: Border(bottom: BorderSide(color: AppColors.lineColor)))
              : null,
          child: Row(
            spacing: Dimensions.oneAndHalfStandardSpacing,
            children: [
              AppIcon(option.icon, size: _iconSize, color: color),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      option.title,
                      style: AppTheme.theme.textTheme.bodyLarge
                          ?.copyWith(color: option.isDangerous ? color : null),
                    ),
                    if (option.subtitle != null)
                      Text(option.subtitle!, style: AppTheme.theme.textTheme.titleMedium),
                  ],
                ),
              ),
              AppIcon(AppIcons.next, color: color),
            ],
          ),
        ),
      ),
    );
  }
}
