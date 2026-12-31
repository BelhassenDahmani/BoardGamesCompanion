import 'package:board_games_companion/common/app_text.dart';
import 'package:board_games_companion/common/app_theme.dart';
import 'package:board_games_companion/models/games_layout.dart';
import 'package:board_games_companion/pages/bgg/bgg_page.dart';
import 'package:board_games_companion/widgets/board_games/games_sliver.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../mocks/app_fonts.dart';
import '../mocks/fake_bgg_ranking.dart';

void main() {
  setUpAll(() => loadAppFonts());
  tearDown(() => gamesLayout.value = GamesLayout.photos);

  testWidgets('GIVEN BGG WHEN filtering THEN the ranking and the popular games follow',
      (tester) async {
    tester.view
      ..physicalSize = const Size(380, 1200)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final bgg = FakeBggRanking();
    Future<void> settle() async {
      for (var i = 0; i < 30; i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
        await tester.pump(const Duration(milliseconds: 300));
      }
    }

    List<GameEntry> games() => tester.widget<GamesSliver>(find.byType(GamesSliver)).games;

    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.theme,
      home: Scaffold(
        body: BggPage(
          hotViewModel: bgg.hotViewModel,
          rankingStore: bgg.createStore(),
          boardGamesStore: bgg.data.boardGamesStore,
          playthroughsStore: bgg.data.playthroughsStore,
        ),
      ),
    ));
    await settle();
    expect(games(), hasLength(100));
    expect(games().first.value, isEmpty);

    await tester.tap(find.text(AppText.gamesLayoutPhotos));
    await settle();
    await tester.tap(find.text(AppText.gamesLayoutList).last);
    await settle();
    expect(games().first.value, '#1');

    await tester.tap(find.text(AppText.playStatsFilterPlayersAll));
    await settle();
    await tester.tap(find.text('6 players').last);
    await settle();
    expect(games().length, inInclusiveRange(30, 36));
    await tester.tap(find.text(AppText.playStatsFilterClear));
    await settle();
    expect(games(), hasLength(100));

    await tester.tap(find.text(AppText.bggHotTab));
    await settle();
    expect([for (final game in games()) game.value], ['#1', '#2']);
    expect(tester.takeException(), isNull);
  });
}
