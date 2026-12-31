import 'package:flutter/material.dart';
import 'package:flutter_mobx/flutter_mobx.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:sprintf/sprintf.dart';

import '../../common/app_colors.dart';
import '../../common/app_icons.dart';
import '../../common/app_text.dart';
import '../../common/app_theme.dart';
import '../../common/dimensions.dart';
import '../../injectable.dart';
import '../../services/app_updates.dart';
import '../../utilities/start_guide.dart';
import '../../widgets/common/app_icon.dart';
import '../../widgets/common/elevated_icon_button.dart';
import '../../widgets/common/language_button.dart';
import '../../widgets/start_guide/start_here.dart';
import '../about/about_page.dart';
import '../bg_stats/bg_stats_export_page.dart';
import '../bgg_sync/bgg_export_page.dart';
import '../community/community_page.dart';
import '../expansions/expansions_page.dart';
import '../finger_picker/finger_picker_page.dart';
import '../game_suggestions/game_suggestions_page.dart';
import '../notifications/update_dialog.dart';
import '../settings/settings_page.dart';
import '../shelf_scan/shelf_scan_page.dart';
import '../statistics/statistics_page.dart';

class HomePageDrawer extends StatelessWidget {
  const HomePageDrawer({this.guide, super.key});

  /// Marks the first steps of new users.
  final StartGuide? guide;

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
                    LanguageButton(),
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
                  Observer(
                    builder: (context) {
                      final guide = this.guide;
                      final isGuided = guide != null &&
                          guide.isNeeded &&
                          (!guide.hasCommunity || !guide.hasBgg);
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (isGuided) const _StartHereTitle(),
                          _MenuItem(
                            icon: AppIcons.community,
                            title: AppText.communityPageTitle,
                            step: !isGuided || guide.hasCommunity
                                ? null
                                : guide.hasAccount
                                    ? 2
                                    : 1,
                            hint: guide?.hasAccount ?? false
                                ? AppText.startCommunityShort
                                : AppText.communitySignUp,
                            onTap: () async =>
                                Navigator.pushNamed(context, CommunityPage.pageRoute),
                          ),
                          // Everybody else gets it from their community, or finds it in the settings
                          if (guide?.lacksBgg ?? false)
                            _MenuItem(
                              icon: AppIcons.online,
                              title: AppText.settingsBggTitle,
                              step: isGuided ? 3 : null,
                              hint: AppText.startBggShort,
                              onTap: () async => Navigator.pushNamed(context, SettingsPage.pageRoute),
                            ),
                        ],
                      );
                    },
                  ),
                  _MenuItem(
                    icon: AppIcons.whatToPlay,
                    title: AppText.suggestionsPageTitle,
                    onTap: () async => Navigator.pushNamed(context, GameSuggestionsPage.pageRoute),
                  ),
                  _MenuItem(
                    icon: AppIcons.statistics,
                    title: AppText.statisticsPageTitle,
                    onTap: () async => Navigator.pushNamed(context, StatisticsPage.pageRoute),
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
                    icon: AppIcons.share,
                    title: AppText.bgStatsTitle,
                    onTap: () async =>
                        Navigator.pushNamed(context, BgStatsExportPage.pageRoute),
                  ),
                  _MenuItem(
                    icon: AppIcons.gift,
                    title: AppText.drawerReleaseNotes,
                    onTap: () => _showPatchNotes(context),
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

Future<void> _showPatchNotes(BuildContext context) async {
  final versions = await getIt<AppUpdates>().loadPatchNotes();
  if (context.mounted) {
    await showPatchNotes(context, versions);
  }
}

class _MenuItem extends StatelessWidget {
  const _MenuItem({
    required this.icon,
    required this.title,
    required this.onTap,
    this.step,
    this.hint,
  });

  final IconData icon;
  final String title;
  final VoidCallback onTap;

  /// Marks the item as one of the first steps when set.
  final int? step;

  /// Only shown for a step.
  final String? hint;

  @override
  Widget build(BuildContext context) {
    final step = this.step;
    final tile = ListTile(
      leading: AppIcon(icon, color: AppColors.accentColor),
      title: Text(
        title,
        style: AppTheme.theme.textTheme.bodyLarge!,
      ),
      subtitle: step == null || hint == null
          ? null
          : Text(hint!, style: AppTheme.theme.textTheme.titleMedium),
      trailing: step == null
          ? null
          : CircleAvatar(
              radius: Dimensions.oneAndHalfStandardSpacing,
              backgroundColor: AppColors.accentColor,
              child: Text(
                '$step',
                style: const TextStyle(
                  color: AppColors.onAccentColor,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
      onTap: onTap,
    );
    if (step == null) {
      return tile;
    }

    return Pulse(
      builder: (value) => Container(
        margin: const EdgeInsets.symmetric(
          horizontal: Dimensions.standardSpacing,
          vertical: Dimensions.halfStandardSpacing,
        ),
        decoration: BoxDecoration(
          borderRadius: AppTheme.defaultBorderRadius,
          border: Border.all(
            color: AppColors.accentColor.withValues(alpha: 0.4 + 0.6 * value),
            width: 2,
          ),
        ),
        child: Material(type: MaterialType.transparency, child: tile),
      ),
    );
  }
}

class _StartHereTitle extends StatelessWidget {
  const _StartHereTitle();

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: Dimensions.doubleStandardSpacing),
        child: Text(
          AppText.startHere.toUpperCase(),
          style: AppTheme.titleTextStyle.copyWith(color: AppColors.accentColor),
        ),
      );
}

class _Footer extends StatelessWidget {
  const _Footer();

  @override
  Widget build(BuildContext context) {
    return const Padding(
      padding: EdgeInsets.all(Dimensions.standardSpacing),
      child: Column(children: [_UpdateButton(), _VersionNumber()]),
    );
  }
}

class _UpdateButton extends StatelessWidget {
  const _UpdateButton();

  @override
  Widget build(BuildContext context) => Observer(
        builder: (context) {
          final updates = getIt.isRegistered<AppUpdates>() ? getIt<AppUpdates>() : null;
          final update = updates?.available;
          return update == null
              ? const SizedBox.shrink()
              : ElevatedIconButton(
                  title: sprintf(AppText.updateButtonFormat, [update.version]),
                  icon: const AppIcon(AppIcons.update, color: AppColors.onAccentColor),
                  onPressed: () => showUpdateDialog(context, updates!, update),
                );
        },
      );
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
