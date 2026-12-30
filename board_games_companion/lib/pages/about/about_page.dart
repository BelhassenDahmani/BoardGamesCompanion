import 'package:flutter/material.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../common/app_colors.dart';
import '../../common/app_icons.dart';
import '../../common/app_language.dart';
import '../../common/app_text.dart';
import '../../common/app_theme.dart';
import '../../common/constants.dart';
import '../../common/dimensions.dart';
import '../../utilities/launcher_helper.dart';
import '../../widgets/about/detail_item.dart';
import '../../widgets/about/section_text.dart';
import '../../widgets/common/app_icon.dart';
import '../../widgets/common/loading_indicator_widget.dart';
import '../../widgets/common/page_container.dart';
import '../../widgets/common/slivers/bgc_sliver_title_header_delegate.dart';
import '../base_page_state.dart';

class AboutPage extends StatefulWidget {
  const AboutPage({super.key});

  static const String pageRoute = '/about';

  @override
  AboutPageState createState() => AboutPageState();
}

class AboutPageState extends BasePageState<AboutPage> {
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(AppText.aboutPageTitle, style: AppTheme.titleTextStyle),
      ),
      body: SafeArea(
        child: Theme(
          data: AppTheme.theme.copyWith(
            dividerTheme: AppTheme.theme.dividerTheme.copyWith(
              space: Dimensions.doubleStandardSpacing,
            ),
          ),
          child: PageContainer(
            child: Column(
              children: <Widget>[
                Expanded(
                  child: CustomScrollView(
                    slivers: [
                      SliverPersistentHeader(
                        delegate: BgcSliverTitleHeaderDelegate.title(
                          primaryTitle: AppText.appTitle,
                        ),
                      ),
                      const SliverToBoxAdapter(child: SectionText(text: AppText.appSlogan)),
                      SliverToBoxAdapter(child: SectionText(text: AppText.aboutPageBasedOn)),
                      SliverPersistentHeader(
                        delegate: BgcSliverTitleHeaderDelegate.title(
                          primaryTitle: AppText.aboutPageContentAndDataSectionTitle,
                        ),
                      ),
                      const _ContentAndDataSection(),
                      const _LicensePageDetailsItem(),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ContentAndDataSection extends StatelessWidget {
  const _ContentAndDataSection();

  static const String bggLogUri = 'assets/bgg-logo.png';

  @override
  Widget build(BuildContext context) {
    return SliverList(
      delegate: SliverChildListDelegate.fixed(
        [
          Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: () => LauncherHelper.launchUri(
                context,
                Constants.boardGameGeekBaseUrl,
                launchMode: LaunchMode.externalApplication,
              ),
              // The logo is black, it can't be seen on the dark theme without a bright background
              child: Align(
                alignment: Alignment.topLeft,
                child: Container(
                  margin: const EdgeInsets.all(Dimensions.standardSpacing),
                  decoration: const BoxDecoration(
                    color: AppColors.whiteColor,
                    borderRadius: AppTheme.defaultBorderRadius,
                  ),
                  child: Image.asset(bggLogUri, height: Dimensions.detailsItemHeight),
                ),
              ),
            ),
          ),
          SectionText(text: AppText.aboutPageContentAndDataBggXmlApiTitle),
        ],
      ),
    );
  }
}

class _LicensePageDetailsItem extends StatelessWidget {
  const _LicensePageDetailsItem();

  @override
  Widget build(BuildContext context) {
    return SliverToBoxAdapter(
      child: FutureBuilder(
        future: PackageInfo.fromPlatform(),
        builder: (_, snapshot) {
          if (snapshot.connectionState == ConnectionState.done &&
              snapshot.hasData &&
              snapshot.data is PackageInfo) {
            return Stack(
              children: <Widget>[
                DetailsItem(
                  title: tr('Licenses', 'Licences'),
                  subtitle: tr('Of the app and everything it is made of', "De l'app et de tout ce qui la compose"),
                  onTap: () {
                    showLicensePage(
                      context: context,
                      applicationName: AppText.appTitle,
                      applicationIcon: Padding(
                        padding: const EdgeInsets.all(
                          Dimensions.doubleStandardSpacing,
                        ),
                        child: Image.asset(
                          'assets/icons/eagle.png',
                          fit: BoxFit.cover,
                          width: 100,
                          height: 100,
                        ),
                      ),
                      applicationVersion: (snapshot.data as PackageInfo).version,
                    );
                  },
                ),
                const Positioned.fill(
                  right: Dimensions.standardSpacing,
                  child: Align(
                    alignment: Alignment.centerRight,
                    child: AppIcon(
                      AppIcons.next,
                      color: AppColors.accentColor,
                    ),
                  ),
                ),
              ],
            );
          }

          return const LoadingIndicator();
        },
      ),
    );
  }
}
