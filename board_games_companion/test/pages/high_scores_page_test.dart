import 'package:board_games_companion/common/app_text.dart';
import 'package:board_games_companion/models/games_layout.dart';
import 'package:board_games_companion/models/high_scores.dart';
import 'package:board_games_companion/models/play_stats_filter.dart';
import 'package:board_games_companion/pages/high_scores/game_high_scores_page.dart';
import 'package:board_games_companion/pages/high_scores/high_scores_page.dart';
import 'package:board_games_companion/widgets/player_statistics/player_statistics_row.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../mocks/fake_community_server.dart';
import '../mocks/player_statistics_test_data.dart';

void main() {
  late FakeCommunityServer server;

  setUp(() {
    server = FakeCommunityServer();
    gamesLayout.value = GamesLayout.list;
    addTearDown(() => gamesLayout.value = GamesLayout.photos);
  });

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 30; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 40)));
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  Future<void> pump(WidgetTester tester, {bool isMine = false}) async {
    tester.view
      ..physicalSize = const Size(400, 1200)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.runAsync(() => server.store.signIn('alex@example.com', 'password'));
    await tester.pumpWidget(MaterialApp(
      home: HighScoresPage(
        store: server.store,
        playsStore: server.playsStore,
        phoneViewModel: server.data.viewModel,
        isMine: isMine,
      ),
    ));
    await settle(tester);
  }

  PlayerStatisticsRow rowOf(WidgetTester tester, String title) => tester
      .widgetList<PlayerStatisticsRow>(find.byType(PlayerStatisticsRow))
      .firstWhere((row) => row.title == title);

  test('GIVEN plays WHEN looking for the records THEN every game counts in its own way', () {
    final data = PlayerStatisticsTestData();
    final games = data.viewModel.highScores(const PlayStatsFilter());
    expect(games.map((game) => game.boardGame.id).toSet(), {'highest', 'lowest'});
    for (final game in games) {
      final points = game.scores.map((score) => score.points).toList();
      final sorted = [...points]..sort();
      expect(points, game.boardGame.id == 'lowest' ? sorted : sorted.reversed);
      // The same as in the statistics of the player
      final best = game.bestOf('alex')!;
      final statistics = data.viewModel
          .statistics(PlayerStatisticsTestData.alex, const PlayStatsFilter())!
          .games
          .firstWhere((other) => other.boardGame.id == game.boardGame.id);
      expect(best.pointsFormatted, statistics.bestScoreFormatted);
      expect(game.bestPerPlayer.map((score) => score.player.id).toSet(), hasLength(3));
    }
  });

  test('GIVEN a tie WHEN sorting THEN the first one keeps the record', () {
    final data = PlayerStatisticsTestData();
    HighScore scoreIn(int index) => HighScore(
          player: PlayerStatisticsTestData.players[index],
          playthrough: data.playthroughs[index],
          points: 10,
        );
    final game = GameHighScores(
      boardGame: PlayerStatisticsTestData.highest,
      numberOfPlays: 2,
      scores: [scoreIn(0), scoreIn(1)],
    );
    expect(game.record.time.isBefore(game.scores.last.time), isTrue);
  });

  testWidgets('GIVEN a community WHEN choosing myself THEN the gap to the record shows up',
      (tester) async {
    server.points = 30;
    await pump(tester);
    expect(rowOf(tester, 'Brass').value, '50');
    expect(rowOf(tester, 'Brass').subtitle, startsWith('alex, '));

    await tester.tap(find.text(AppText.highScoresEverybody));
    await settle(tester);
    await tester.tap(find.text('blake').last);
    await settle(tester);
    expect(rowOf(tester, 'Brass').value, '42');
    expect(rowOf(tester, 'Brass').subtitle, 'Record 50 by alex, 8 apart');

    await tester.tap(find.text(AppText.highScoresOnlyRecords));
    await settle(tester);
    expect(find.text('Brass'), findsNothing);
    expect(find.text(AppText.highScoresNone), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('GIVEN a game WHEN opening it THEN its best scores are ranked', (tester) async {
    await pump(tester, isMine: true);
    expect(rowOf(tester, 'Brass').subtitle, startsWith('The record, '));
    await tester.tap(find.text('Brass'));
    await settle(tester);
    expect(find.byType(GameHighScoresPage), findsOneWidget);
    expect(find.text('#1'), findsOneWidget);
    expect(find.text('blake'), findsNothing);

    await tester.tap(find.text(AppText.statisticsMe).last);
    await settle(tester);
    await tester.tap(find.text(AppText.highScoresEverybody).last);
    await settle(tester);
    await tester.tap(find.text(AppText.highScoresOnePerPlayer));
    await settle(tester);
    expect(
      tester
          .widgetList<PlayerStatisticsRow>(find.byType(PlayerStatisticsRow))
          .map((row) => (row.title, row.value)),
      [('alex', '50'), ('blake', '42')],
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('GIVEN this phone WHEN choosing it THEN its own plays count', (tester) async {
    await pump(tester);
    await tester.tap(find.text('TNDice'));
    await settle(tester);
    await tester.tap(find.text(AppText.highScoresPhone).last);
    await settle(tester);
    expect(find.text(PlayerStatisticsTestData.lowest.name), findsOneWidget);
    expect(find.text('Azul'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
