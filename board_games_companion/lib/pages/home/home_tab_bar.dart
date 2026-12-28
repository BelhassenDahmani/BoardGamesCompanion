import 'package:convex_bottom_bar/convex_bottom_bar.dart';
import 'package:flutter/material.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';

import '../../common/app_colors.dart';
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
            if (hasCommunity) _tab(AppText.homePageCommunityTabTitle, Icons.groups),
            _tab(AppText.homePageCollectionsTabTitle, Icons.grid_on),
            _tab(AppText.homePagePlaysTabTitle, Icons.video_library),
            _tab(AppText.homePageGamesPlayersTabTitle, Icons.group),
            _tab(AppText.homePageHotBoardGamesTabTitle, FontAwesomeIcons.fireFlameCurved),
            _tab(AppText.profilePageTitle, Icons.account_circle),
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
