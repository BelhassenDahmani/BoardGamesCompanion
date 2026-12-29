import 'package:board_games_companion/common/app_text.dart';
import 'package:board_games_companion/common/app_theme.dart';
import 'package:board_games_companion/pages/community/community_page.dart';
import 'package:board_games_companion/pages/home/home_page_drawer.dart';
import 'package:board_games_companion/pages/settings/settings_page.dart';
import 'package:board_games_companion/services/bgg_token_service.dart';
import 'package:board_games_companion/utilities/start_guide.dart';
import 'package:board_games_companion/widgets/start_guide/start_here.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:package_info_plus/package_info_plus.dart';

import '../mocks/app_fonts.dart';
import '../mocks/fake_community_server.dart';
import '../mocks/player_statistics_test_data.dart';
import '../mocks/temporary_file_service.dart';

void main() {
  setUpAll(() async {
    await loadAppFonts();
    PackageInfo.setMockInitialValues(
      appName: '',
      packageName: '',
      version: '',
      buildNumber: '',
      buildSignature: '',
    );
  });

  testWidgets('GIVEN a new user WHEN following the steps THEN the marks go away', (tester) async {
    tester.view
      ..physicalSize = const Size(360, 1100)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final server = FakeCommunityServer();
    final tokenService = BggTokenService(TemporaryFileService());
    final guide = StartGuide(
      server.store,
      tokenService,
      // Without games of their own
      PlayerStatisticsTestData().boardGamesStore,
    );
    final pushedRoutes = <String?>[];
    Future<void> settle() async {
      for (var i = 0; i < 5; i++) {
        await tester.pump(const Duration(milliseconds: 300));
      }
    }

    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.theme,
      home: Scaffold(
        appBar: AppBar(leading: const StartHereMenuButton()),
        drawer: HomePageDrawer(guide: guide),
        body: StartHere(guide: guide),
      ),
      onGenerateRoute: (settings) {
        pushedRoutes.add(settings.name);
        return MaterialPageRoute<dynamic>(builder: (_) => const SizedBox(), settings: settings);
      },
    ));
    await settle();
    expect(guide.isNeeded, isTrue);
    await tester.tap(find.text(AppText.startCommunityTitle));
    expect(pushedRoutes.last, CommunityPage.pageRoute);
    await settle();
    tester.state<NavigatorState>(find.byType(Navigator)).pop();
    await settle();

    await tester.tap(find.byTooltip(AppText.startHereMenu));
    await settle();
    expect(find.text(AppText.startCommunityShort), findsOneWidget);
    // Nobody has to look for a token before joining
    expect(find.text(AppText.settingsBggTitle), findsNothing);

    await tester.runAsync(() => server.store.signIn('alex@example.com', 'password'));
    await settle();
    expect(find.text(AppText.startCommunityShort), findsNothing);
    expect(find.text(AppText.startBggShort), findsOneWidget);
    await tester.tap(find.text(AppText.settingsBggTitle));
    expect(pushedRoutes.last, SettingsPage.pageRoute);

    await tester.runAsync(() => tokenService.saveShared('token'));
    await settle();
    expect(guide.isNeeded, isFalse);
    tester.state<NavigatorState>(find.byType(Navigator)).pop();
    await settle();
    expect(find.text(AppText.communityPageTitle), findsOneWidget);
    expect(find.text(AppText.settingsBggTitle), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
