import 'package:board_games_companion/common/app_text.dart';
import 'package:board_games_companion/common/app_theme.dart';
import 'package:board_games_companion/pages/plays/plays_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../mocks/app_fonts.dart';
import '../mocks/player_statistics_test_data.dart';

void main() {
  setUpAll(() => loadAppFonts());

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 300));
    }
  }

  testWidgets('GIVEN many plays WHEN searching and filtering THEN only the matching ones are left',
      (tester) async {
    tester.view
      ..physicalSize = const Size(380, 1600)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final data = PlayerStatisticsTestData();
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.theme,
      home: Scaffold(body: PlaysPage(viewModel: data.playsViewModel())),
    ));
    await settle(tester);
    expect(find.text('24 plays'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'together');
    await settle(tester);
    expect(find.text('4 of 24 plays'), findsOneWidget);
    expect(find.text('Fewest Points'), findsNothing);

    await tester.tap(find.text(AppText.playStatsFilterClear));
    await settle(tester);
    expect(find.text('24 plays'), findsOneWidget);

    await tester.tap(find.text(AppText.playSearchFilters));
    await settle(tester);
    await tester.tap(find.text(AppText.playSearchAddPlayer));
    await settle(tester);
    await tester.tap(find.text('Casey'));
    await settle(tester);
    expect(find.text('18 of 24 plays'), findsOneWidget);
    expect(find.text('Filters (1)'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
