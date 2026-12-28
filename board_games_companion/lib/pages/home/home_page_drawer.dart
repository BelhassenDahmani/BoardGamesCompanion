import 'package:flutter/material.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:sprintf/sprintf.dart';

import '../../common/app_colors.dart';
import '../../common/app_icons.dart';
import '../../common/app_text.dart';
import '../../common/app_theme.dart';
import '../../common/dimensions.dart';
import '../../widgets/common/app_icon.dart';
import '../about/about_page.dart';
import '../bgg_sync/bgg_export_page.dart';
import '../community/community_page.dart';
import '../expansions/expansions_page.dart';
import '../finger_picker/finger_picker_page.dart';
import '../game_suggestions/game_suggestions_page.dart';
import '../period_review/period_review_page.dart';
import '../settings/settings_page.dart';
import '../shelf_scan/shelf_scan_page.dart';

class HomePageDrawer extends StatelessWidget {
  const HomePageDrawer({super.key});

  @override
  Widget build(BuildContext context) {
    return Drawer(
      child: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Container(
              color: AppColors.primaryColor,
              child: const Padding(
                padding: EdgeInsets.symmetric(
                  horizontal: Dimensions.doubleStandardSpacing,
                  vertical: Dimensions.doubleStandardSpacing * 2,
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.end,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Center(child: Image(image: AssetImage('assets/icons/eagle.png'), height: 130)),
                    SizedBox(height: Dimensions.standardSpacing),
                    Text(AppText.appTitle, style: AppTheme.titleTextStyle),
                    SizedBox(height: Dimensions.halfStandardSpacing),
                    Text(AppText.appSlogan, style: AppTheme.subTitleTextStyle),
                  ],
                ),
              ),
            ),
            Expanded(
              child: ListView(
                padding: EdgeInsets.zero,
                children: [
                  const SizedBox(height: Dimensions.standardSpacing),
                  _MenuItem(
                    icon: AppIcons.community,
                    title: AppText.communityPageTitle,
                    onTap: () async => Navigator.pushNamed(context, CommunityPage.pageRoute),
                  ),
                  _MenuItem(
                    icon: AppIcons.whatToPlay,
                    title: AppText.suggestionsPageTitle,
                    onTap: () async => Navigator.pushNamed(context, GameSuggestionsPage.pageRoute),
                  ),
                  _MenuItem(
                    icon: AppIcons.recap,
                    title: AppText.reviewPageTitle,
                    onTap: () async => Navigator.pushNamed(context, PeriodReviewPage.pageRoute),
                  ),
                  _MenuItem(
                    icon: AppIcons.whoStarts,
                    title: AppText.fingerPickerTitle,
                    onTap: () async => Navigator.pushNamed(context, FingerPickerPage.pageRoute),
                  ),
                  _MenuItem(
                    icon: AppIcons.expansions,
                    title: AppText.expansionsPageTitle,
                    onTap: () async => Navigator.pushNamed(context, ExpansionsPage.pageRoute),
                  ),
                  _MenuItem(
                    icon: AppIcons.scan,
                    title: AppText.shelfPageTitle,
                    onTap: () async => Navigator.pushNamed(context, ShelfScanPage.pageRoute),
                  ),
                  _MenuItem(
                    icon: AppIcons.missingOnBgg,
                    title: AppText.bggExportPageTitle,
                    onTap: () async => Navigator.pushNamed(context, BggExportPage.pageRoute),
                  ),
                  _MenuItem(
                    icon: AppIcons.info,
                    title: AppText.aboutPageTitle,
                    onTap: () async => Navigator.pushNamed(context, AboutPage.pageRoute),
                  ),
                  const SizedBox(height: Dimensions.standardSpacing),
                  const Divider(),
                  const SizedBox(height: Dimensions.standardSpacing),
                  _MenuItem(
                    icon: AppIcons.settings,
                    title: AppText.settingsPageTitle,
                    onTap: () async => Navigator.pushNamed(context, SettingsPage.pageRoute),
                  ),
                ],
              ),
            ),
            const Divider(),
            const _Footer(),
          ],
        ),
      ),
    );
  }
}

class _MenuItem extends StatelessWidget {
  const _MenuItem({
    required this.icon,
    required this.title,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: AppIcon(icon, color: AppColors.accentColor),
      title: Text(
        title,
        style: AppTheme.theme.textTheme.bodyLarge!,
      ),
      onTap: onTap,
    );
  }
}

class _Footer extends StatelessWidget {
  const _Footer();

  @override
  Widget build(BuildContext context) {
    return const Padding(
      padding: EdgeInsets.all(Dimensions.standardSpacing),
      child: _VersionNumber(),
    );
  }
}

class _VersionNumber extends StatelessWidget {
  const _VersionNumber();

  @override
  Widget build(BuildContext context) {
    return FutureBuilder(
      future: PackageInfo.fromPlatform(),
      builder: (_, snapshot) {
        if (snapshot.connectionState == ConnectionState.done &&
            snapshot.hasData &&
            snapshot.data is PackageInfo) {
          return Center(
            child: Text(
              sprintf(
                  AppText.drawerVersionFormat, <String>[(snapshot.data as PackageInfo).version]),
              style: AppTheme.subTitleTextStyle,
            ),
          );
        }

        return const SizedBox();
      },
    );
  }
}
