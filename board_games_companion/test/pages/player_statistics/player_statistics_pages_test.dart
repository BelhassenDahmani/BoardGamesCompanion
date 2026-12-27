import 'package:board_games_companion/common/app_text.dart';
import 'package:board_games_companion/common/app_theme.dart';
import 'package:board_games_companion/models/bgg/bgg_play_record.dart';
import 'package:board_games_companion/models/navigation/edit_playthrough_page_arguments.dart';
import 'package:board_games_companion/models/navigation/player_statistics_page_arguments.dart';
import 'package:board_games_companion/models/play_stats_filter.dart';
import 'package:board_games_companion/pages/edit_playthrough/edit_playthrough_page.dart';
import 'package:board_games_companion/pages/player/player_page.dart';
import 'package:board_games_companion/pages/player/player_view_model.dart';
import 'package:board_games_companion/pages/player_statistics/player_games_page.dart';
import 'package:board_games_companion/pages/player_statistics/player_plays_page.dart';
import 'package:board_games_companion/pages/player_statistics/players_comparison_page.dart';
import 'package:board_games_companion/pages/player_statistics/players_ranking_page.dart';
import 'package:board_games_companion/pages/players/players_page.dart';
import 'package:board_games_companion/pages/players/players_view_model.dart';
import 'package:board_games_companion/widgets/player/player_statistics_tabs.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../mocks/app_fonts.dart';
import '../../mocks/player_statistics_test_data.dart';

void main() {
  const alex = PlayerStatisticsTestData.alex;
  const blake = PlayerStatisticsTestData.blake;
  late PlayerStatisticsTestData data;
  late List<RouteSettings> pushedRoutes;

  setUpAll(() => loadAppFonts());

  setUp(() {
    data = PlayerStatisticsTestData();
    pushedRoutes = [];
  });

  Future<void> pump(WidgetTester tester, Widget page) async {
    tester.view
      ..physicalSize = const Size(360, 3000)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.theme,
      home: page,
      onGenerateRoute: (settings) {
        pushedRoutes.add(settings);
        return MaterialPageRoute<dynamic>(builder: (_) => const SizedBox(), settings: settings);
      },
    ));
    await tester.pumpAndSettle();
  }

  group('GIVEN plays of a few players ', () {
    testWidgets('WHEN ranking by plays THEN players are sorted by plays', (tester) async {
      await pump(tester, PlayersRankingPage(viewModel: data.viewModel));
      await tester.tap(find.text(AppText.playersRankingWins).first);
      await tester.pumpAndSettle();
      await tester.tap(find.text(AppText.playersRankingPlays).last);
      await tester.pumpAndSettle();

      final alexPosition = tester.getTopLeft(find.text('Alex')).dy;
      expect(tester.getTopLeft(find.text('Casey')).dy, greaterThan(alexPosition));
      expect(find.text('24'), findsNWidgets(2));
      expect(find.text('18'), findsOneWidget);
    });

    testWidgets('WHEN ranking a single game THEN scores can be ranked', (tester) async {
      await pump(
        tester,
        PlayersRankingPage(
          viewModel: data.viewModel,
          initialFilter: PlayStatsFilter(boardGameId: PlayerStatisticsTestData.lowest.id),
        ),
      );
      await tester.tap(find.text(AppText.playersRankingWins).first);
      await tester.pumpAndSettle();
      await tester.tap(find.text(AppText.playersRankingBestScore).last);
      await tester.pumpAndSettle();
      expect(find.text('Alex'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('WHEN comparing two players THEN shared plays can be opened', (tester) async {
      await pump(
        tester,
        PlayersComparisonPage(
          viewModel: data.viewModel,
          initialPlayer: alex,
          initialOpponent: blake,
        ),
      );
      await tester.tap(find.text('24 plays together'));
      final arguments = pushedRoutes.single.arguments! as PlayerPlaysPageArguments;
      expect(pushedRoutes.single.name, PlayerPlaysPage.pageRoute);
      expect(arguments.opponent, blake);
    });

    testWidgets('WHEN tapping on a play THEN its details are opened', (tester) async {
      await pump(tester, PlayerPlaysPage(viewModel: data.viewModel, player: alex));
      await tester.tap(find.text(PlayerStatisticsTestData.highest.name).first);
      final arguments = pushedRoutes.single.arguments! as EditPlaythroughPageArguments;
      expect(pushedRoutes.single.name, EditPlaythroughPage.pageRoute);
      expect(arguments.playthroughId, 'play0');
    });

    testWidgets('WHEN searching for a game THEN only matching games are listed', (tester) async {
      await pump(tester, PlayerGamesPage(viewModel: data.viewModel, player: alex));
      expect(find.text('Together'), findsOneWidget);
      await tester.enterText(find.byType(TextField), 'points few');
      await tester.pumpAndSettle();
      expect(find.text('Together'), findsNothing);
      expect(find.text('Fewest Points'), findsOneWidget);
    });

    testWidgets('WHEN searching for a player THEN only matching players are shown', (tester) async {
      final viewModel = PlayersViewModel(data.playersStore);
      addTearDown(viewModel.dispose);
      await pump(tester, Scaffold(body: PlayersPage(viewModel: viewModel)));
      expect(find.text('Casey'), findsOneWidget);
      await tester.enterText(find.byType(TextField), 'alex');
      await tester.pumpAndSettle();
      expect(find.text('Casey'), findsNothing);
      expect(find.text('Alex'), findsOneWidget);
    });

    testWidgets('WHEN tapping on the stats of a player THEN their games are opened',
        (tester) async {
      final viewModel = PlayerViewModel(data.playersStore)..setPlayer(alex);
      await pump(tester, PlayerPage(
          viewModel: viewModel,
          statisticsViewModel: data.viewModel,
          extrasStore: data.extrasStore,
        ));
      await tester.tap(find.text(AppText.playerStatsDifferentGames));
      expect(pushedRoutes.single.name, PlayerGamesPage.pageRoute);
    });

    testWidgets('WHEN I am known THEN plays with me and elsewhere are kept apart', (tester) async {
      await tester.runAsync(() async {
        await data.extrasStore.setMyPlayerId(alex.id);
        await data.extrasStore.setElsewherePlays(blake.id, [
          BggPlayRecord(
            id: 1,
            boardGameId: '1',
            boardGameName: 'Played elsewhere',
            date: DateTime(2024),
            players: const [BggRecordPlayer(name: 'Dana')],
          ),
        ]);
      });
      await pump(
        tester,
        Scaffold(
          body: SingleChildScrollView(
            child: PlayerStatisticsTabs(viewModel: data.viewModel, player: blake),
          ),
        ),
      );
      expect(find.text('24'), findsWidgets);
      expect(find.text('Played elsewhere'), findsNothing);

      await tester.tap(find.text(AppText.playerStatsElsewhere));
      await tester.pumpAndSettle();
      expect(find.text('Played elsewhere'), findsOneWidget);
      expect(find.text('24'), findsNothing);

      await tester.tap(find.text('Played elsewhere'));
      final arguments = pushedRoutes.single.arguments! as PlayerPlaysPageArguments;
      expect(arguments.isElsewhere, isTrue);
    });
  });
}
