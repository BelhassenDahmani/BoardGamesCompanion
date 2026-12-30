import 'package:board_games_companion/common/app_language.dart';
import 'package:board_games_companion/common/app_text.dart';
import 'package:board_games_companion/common/app_theme.dart';
import 'package:board_games_companion/mixins/import_collection.dart';
import 'package:board_games_companion/pages/community/community_page.dart';
import 'package:board_games_companion/pages/home/home_page_drawer.dart';
import 'package:board_games_companion/pages/settings/settings_page.dart';
import 'package:board_games_companion/services/bgg_token_service.dart';
import 'package:board_games_companion/services/board_games_geek_service.dart';
import 'package:board_games_companion/utilities/start_guide.dart';
import 'package:board_games_companion/widgets/common/language_button.dart';
import 'package:board_games_companion/widgets/start_guide/start_here.dart';
import 'package:flutter/material.dart';
import 'package:flutter_mobx/flutter_mobx.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' show Response;
import 'package:intl/intl.dart' show DateFormat;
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
        body: SingleChildScrollView(child: StartHere(guide: guide)),
      ),
      onGenerateRoute: (settings) {
        pushedRoutes.add(settings.name);
        return MaterialPageRoute<dynamic>(builder: (_) => const SizedBox(), settings: settings);
      },
    ));
    await settle();
    expect(guide.isNeeded, isTrue);
    expect(find.text(AppText.startCommunityNoAccount), findsOneWidget);
    expect(find.text(AppText.startBggTitle), findsOneWidget);
    expect(find.text(AppText.usernameSend), findsNothing);
    await tester.tap(find.text(AppText.startWithoutTitle));
    await settle();
    expect(find.textContaining(AppText.settingsBggWhat.last), findsOneWidget);
    await tester.ensureVisible(find.text(AppText.startAccountTitle));
    await tester.tap(find.text(AppText.startAccountTitle));
    expect(pushedRoutes.last, CommunityPage.pageRoute);
    await settle();
    tester.state<NavigatorState>(find.byType(Navigator)).pop();
    await settle();

    await tester.tap(find.byTooltip(AppText.startHereMenu));
    await settle();
    expect(find.text(AppText.communitySignUp), findsOneWidget);
    // Nobody has to look for a token before joining
    expect(find.text(AppText.settingsBggTitle), findsNothing);

    await tester.runAsync(() => server.store.signIn('alex@example.com', 'password'));
    await settle();
    expect(find.text(AppText.startCommunityShort), findsNothing);
    expect(find.text(AppText.startBggShort), findsOneWidget);
    expect(find.text(AppText.startBggNotSharedTitle), findsOneWidget);
    await tester.tap(find.text(AppText.settingsBggTitle));
    expect(pushedRoutes.last, SettingsPage.pageRoute);

    await tester.runAsync(() => tokenService.saveShared('token'));
    await settle();
    // Only the games are missing
    expect(guide.isNeeded, isTrue);
    expect(guide.hasGames, isFalse);
    tester.state<NavigatorState>(find.byType(Navigator)).pop();
    await settle();
    expect(find.text(AppText.communityPageTitle), findsOneWidget);
    expect(find.text(AppText.settingsBggTitle), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('GIVEN the language button WHEN tapping it THEN the texts change', (tester) async {
    await tester.runAsync(initializeDates);
    addTearDown(() => changeLanguage(AppLanguage.english));
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.theme,
      home: Scaffold(
        body: Column(
          children: [
            const LanguageButton(),
            Observer(builder: (_) => Text(AppText.startHere)),
          ],
        ),
      ),
    ));
    expect(find.text('Start here'), findsOneWidget);
    await tester.tap(find.text('FR'));
    await tester.pump();
    expect(find.text('Commence ici'), findsOneWidget);
    expect(DateFormat('EEEE').format(DateTime(2026, 12, 30)), 'mercredi');
    await tester.tap(find.text('EN'));
    await tester.pump();
    expect(find.text('Start here'), findsOneWidget);
    expect(DateFormat('EEEE').format(DateTime(2026, 12, 30)), 'Wednesday');
  });

  testWidgets('GIVEN no key WHEN BGG is needed THEN the way to get it is explained',
      (tester) async {
    String? pushedRoute;
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.theme,
      home: Scaffold(
        body: Builder(
          builder: (context) => TextButton(
            onPressed: () => showMissingBggKey(context, hasCommunity: false),
            child: const Text('import'),
          ),
        ),
      ),
      onGenerateRoute: (settings) {
        pushedRoute = settings.name;
        return MaterialPageRoute<dynamic>(builder: (_) => const SizedBox(), settings: settings);
      },
    ));
    await tester.tap(find.text('import'));
    await tester.pumpAndSettle();
    expect(find.text(AppText.importNeedsKeyNoAccount), findsOneWidget);
    await tester.tap(find.text(AppText.importGoToCommunity));
    await tester.pumpAndSettle();
    expect(pushedRoute, CommunityPage.pageRoute);
  });

  test('GIVEN answers of BGG WHEN importing a collection THEN each problem has its reason', () {
    const invalidUser =
        '<errors><error><message>Invalid username specified</message></error></errors>';
    expect(describeCollectionProblem(Response('<items/>', 200)), isNull);
    expect(describeCollectionProblem(Response(invalidUser, 200)), AppText.bggSyncUserNotFound);
    expect(describeCollectionProblem(Response('', 401)), AppText.bggSyncTokenRefused);
    expect(describeCollectionProblem(Response('', 503)), AppText.bggSyncBusy);
    expect(describeCollectionProblem(Response('', 404)), AppText.bggSyncUnexpectedAnswer);
  });
}
