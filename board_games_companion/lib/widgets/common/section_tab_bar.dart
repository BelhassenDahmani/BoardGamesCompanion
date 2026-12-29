import 'package:flutter/material.dart';

import '../../common/app_colors.dart';
import '../../common/app_theme.dart';
import '../../common/dimensions.dart';

/// Text tabs below the title of a page, which scroll when they don't fit.
class SectionTabBar extends StatelessWidget implements PreferredSizeWidget {
  const SectionTabBar({required this.titles, this.controller, super.key});

  final List<String> titles;
  final TabController? controller;

  @override
  Size get preferredSize => const Size.fromHeight(kTextTabBarHeight);

  @override
  Widget build(BuildContext context) => TabBar(
        controller: controller,
        isScrollable: true,
        tabAlignment: TabAlignment.center,
        labelPadding: const EdgeInsets.symmetric(horizontal: Dimensions.standardSpacing),
        labelColor: AppColors.accentColor,
        unselectedLabelColor: AppColors.secondaryTextColor,
        labelStyle: const TextStyle(
          fontFamily: AppTheme.fontFamily,
          fontSize: Dimensions.standardFontSize,
          fontWeight: FontWeight.w600,
        ),
        tabs: [for (final title in titles) Tab(text: title)],
      );
}

/// Keeps what was typed and how far it was scrolled while another tab is shown.
class KeptTab extends StatefulWidget {
  const KeptTab({required this.child, super.key});

  final Widget child;

  @override
  State<KeptTab> createState() => _KeptTabState();
}

class _KeptTabState extends State<KeptTab> with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return widget.child;
  }
}
