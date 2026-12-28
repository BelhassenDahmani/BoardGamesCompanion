import 'package:convex_bottom_bar/convex_bottom_bar.dart';
import 'package:flutter/material.dart';

import '../../common/app_colors.dart';
import '../../common/app_icons.dart';
import '../../common/app_text.dart';
import '../../common/dimensions.dart';
import '../../widgets/bottom_tab_icon.dart';

/// The tabs at the bottom, with one more when a community is the home page.
class HomeTabBar extends StatelessWidget {
  const HomeTabBar({
    required this.hasCommunity,
    this.controller,
    this.onTap,
    this.initialIndex = 0,
    super.key,
  });

  /// The longest titles have to fit on one line, also on a narrow phone.
  static const double _textScale = 0.85;
  static const double _textScaleWithCommunity = 0.72;

  final bool hasCommunity;
  final TabController? controller;
  final ValueChanged<int>? onTap;
  final int initialIndex;

  @override
  Widget build(BuildContext context) => MediaQuery(
        data: MediaQuery.of(context).copyWith(
          textScaler: TextScaler.linear(hasCommunity ? _textScaleWithCommunity : _textScale),
        ),
        child: ConvexAppBar(
          controller: controller,
          backgroundColor: AppColors.bottomTabBackgroundColor,
          top: -Dimensions.bottomTabTopHeight,
          items: <TabItem<BottomTabIcon>>[
            if (hasCommunity) _tab(AppText.homePageCommunityTabTitle, AppIcons.community),
            _tab(AppText.homePageCollectionsTabTitle, AppIcons.gameShelf),
            _tab(AppText.homePagePlaysTabTitle, AppIcons.plays),
            _tab(AppText.homePageGamesPlayersTabTitle, AppIcons.allPlayers),
            _tab(AppText.homePageHotBoardGamesTabTitle, AppIcons.hot),
            _tab(AppText.profilePageTitle, AppIcons.profile),
          ],
          initialActiveIndex: initialIndex,
          activeColor: AppColors.accentColor,
          color: AppColors.inactiveBottomTabColor,
          onTap: onTap,
        ),
      );

  TabItem<BottomTabIcon> _tab(String title, IconData icon) => TabItem<BottomTabIcon>(
        title: title,
        icon: BottomTabIcon(iconData: icon),
        activeIcon: BottomTabIcon(iconData: icon, isActive: true),
      );
}
