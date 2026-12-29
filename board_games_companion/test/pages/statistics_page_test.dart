import 'package:board_games_companion/common/app_text.dart';
import 'package:board_games_companion/common/app_theme.dart';
import 'package:board_games_companion/models/navigation/player_statistics_page_arguments.dart';
import 'package:board_games_companion/pages/player_statistics/player_plays_page.dart';
import 'package:board_games_companion/pages/playthroughs/playthroughs_page.dart';
import 'package:board_games_companion/pages/statistics/statistics_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../mocks/app_fonts.dart';
import '../mocks/fake_community_server.dart';
import '../mocks/player_statistics_test_data.dart';

void main() {
  setUpAll(() => loadAppFonts());

  testWidgets('GIVEN plays WHEN going through the statistics THEN everything is there',
      (tester) async {
    tester.view
      ..physicalSize = const Size(380, 2400)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final server = FakeCommunityServer();
    final data = server.data;
    final pushedRoutes = <RouteSettings>[];
    await tester.runAsync(() => data.extrasStore.setMyPlayerId(PlayerStatisticsTestData.alex.id));
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.theme,
      home: StatisticsPage(
        viewModel: data.viewModel,
        communityStore: server.store,
        playsStore: server.playsStore,
      ),
      onGenerateRoute: (settings) {
        pushedRoutes.add(settings);
        return MaterialPageRoute<dynamic>(builder: (_) => const SizedBox(), settings: settings);
      },
    ));
    await tester.pumpAndSettle();
    Future<void> open(String title) async {
      await tester.ensureVisible(find.widgetWithText(Tab, title));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(Tab, title));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    }

    // The recap comes first
    expect(find.text(AppText.reviewShare).evaluate().length +
        find.text(AppText.reviewNothingPlayed).evaluate().length, 1);

    await open(AppText.playerTabStats);
    expect(find.text(AppText.playerStatsOverallSectionTitle), findsOneWidget);
    await tester.tap(find.text(AppText.playStatsFilterTypeAll));
    await tester.pumpAndSettle();
    await tester.tap(find.text(AppText.playStatsFilterTypeCoop).last);
    await tester.pumpAndSettle();
    expect(find.text(AppText.playerStatsCompetitive), findsNothing);
    await tester.tap(find.text(AppText.playerStatsTotalPlays));
    await tester.pumpAndSettle();
    expect(pushedRoutes.last.name, PlayerPlaysPage.pageRoute);
    expect((pushedRoutes.last.arguments! as PlayerPlaysPageArguments).filter.isActive, isTrue);
    tester.state<NavigatorState>(find.byType(Navigator)).pop();
    await tester.pumpAndSettle();

    await open(AppText.playerTabGames);
    await open(AppText.playerTabRivals);
    await open(AppText.playerTabActivity);
    await open(AppText.statisticsByGameTab);
    await tester.tap(find.text('Fewest Points'));
    await tester.pumpAndSettle();
    expect(pushedRoutes.last.name, PlaythroughsPage.pageRoute);
    tester.state<NavigatorState>(find.byType(Navigator)).pop();
    await tester.pumpAndSettle();

    await open(AppText.playersRankingPageTitle);
    expect(find.text('Casey'), findsOneWidget);
    await open(AppText.playersComparisonPageTitle);
    expect(find.text('Alex'), findsWidgets);
  });
}
