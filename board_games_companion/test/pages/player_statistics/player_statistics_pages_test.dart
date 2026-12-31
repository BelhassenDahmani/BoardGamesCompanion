import 'package:board_games_companion/common/app_text.dart';
import 'package:board_games_companion/common/app_theme.dart';
import 'package:board_games_companion/models/bgg/bgg_play_record.dart';
import 'package:board_games_companion/models/games_layout.dart';
import 'package:board_games_companion/models/hive/board_game_details.dart';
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
import 'package:board_games_companion/pages/player_statistics/players_shared_games_page.dart';
import 'package:board_games_companion/pages/players/players_page.dart';
import 'package:board_games_companion/pages/players/players_view_model.dart';
import 'package:board_games_companion/widgets/player/player_statistics_tabs.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobx/mobx.dart' show ObservableMap;
import 'package:mocktail/mocktail.dart';

import '../../mocks/app_fonts.dart';
import '../../mocks/player_statistics_test_data.dart';
import 'package:board_games_companion/widgets/player_statistics/player_statistics_row.dart';
import 'package:board_games_companion/widgets/player/player_profile_statistics_section.dart';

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

    testWidgets('WHEN comparing two players THEN games never played together can be opened',
        (tester) async {
      await pump(
        tester,
        PlayersComparisonPage(
          viewModel: data.viewModel,
          initialPlayer: alex,
          initialOpponent: blake,
        ),
      );
      await tester.tap(find.text(AppText.sharedGamesApartRow));
      await tester.pumpAndSettle();
      final arguments = pushedRoutes.single.arguments! as PlayersSharedGamesPageArguments;
      expect(arguments.isTogether, isFalse);
    });

    testWidgets('WHEN listing shared games THEN they can be sorted by name', (tester) async {
      gamesLayout.value = GamesLayout.list;
      addTearDown(() => gamesLayout.value = GamesLayout.photos);
      await pump(
        tester,
        PlayersSharedGamesPage(viewModel: data.viewModel, player: alex, opponent: blake),
      );
      double positionOf(String name) => tester.getTopLeft(find.text(name)).dy;
      expect(
        positionOf(PlayerStatisticsTestData.coop.name),
        greaterThan(positionOf(PlayerStatisticsTestData.highest.name)),
      );

      await tester.tap(find.text(AppText.playerGamesSortByPlays));
      await tester.pumpAndSettle();
      await tester.tap(find.text(AppText.playerGamesSortByName).last);
      await tester.pumpAndSettle();
      expect(
        positionOf(PlayerStatisticsTestData.highest.name),
        lessThan(positionOf(PlayerStatisticsTestData.coop.name)),
      );
      expect(
        positionOf(PlayerStatisticsTestData.lowest.name),
        lessThan(positionOf(PlayerStatisticsTestData.highest.name)),
      );
      expect(tester.takeException(), isNull);
    });

    test('WHEN looking for shared games THEN owned games nobody played are never together', () {
      const unplayed = BoardGameDetails(id: 'unplayed', name: 'Unplayed', isOwned: true);
      const expansion =
          BoardGameDetails(id: 'exp', name: 'Expansion', isOwned: true, isExpansion: true);
      when(() => data.boardGamesStore.allBoardGamesMap).thenReturn(ObservableMap.of({
        for (final game in [...PlayerStatisticsTestData.boardGames, unplayed, expansion])
          game.id: game,
      }));
      final games = data.viewModel.sharedGames(alex, blake, const PlayStatsFilter());
      expect(games.where((g) => g.playsTogether > 0), hasLength(3));
      expect(games.where((g) => g.playsTogether == 0).map((g) => g.boardGame.id), ['unplayed']);
      expect(games.map((g) => g.playsTogether).reduce((a, b) => a + b), 24);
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

    testWidgets('WHEN sorting plays by score THEN the best ones of the player come first',
        (tester) async {
      await pump(tester, PlayerPlaysPage(viewModel: data.viewModel, player: alex));
      await tester.tap(find.text(AppText.playsSortNewest));
      await tester.pumpAndSettle();
      await tester.tap(find.text(AppText.playsSortHighestScore).last);
      await tester.pumpAndSettle();
      final points = tester
          .widgetList<PlayerStatisticsRow>(find.byType(PlayerStatisticsRow))
          .map((row) => RegExp(r'(\d+) pts').firstMatch(row.subtitle!)?.group(1))
          .nonNulls
          .map(int.parse)
          .toList();
      expect(points.length, greaterThan(1));
      expect(points, [...points]..sort((score, otherScore) => otherScore.compareTo(score)));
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
      final viewModel = PlayersViewModel(data.playersStore, data.playthroughsStore);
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
      expect(find.text(AppText.playerPageUpdatePlayerButtonText), findsOneWidget);
      await tester.tap(find.text(AppText.playerTabStats));
      await tester.pumpAndSettle();
      expect(find.text(AppText.playerPageUpdatePlayerButtonText), findsNothing);
      await tester.tap(find.text(AppText.playerStatsDifferentGames));
      expect(pushedRoutes.single.name, PlayerGamesPage.pageRoute);
    });

    testWidgets('WHEN switching tabs THEN each one has its own part and the plays stay picked',
        (tester) async {
      await tester.runAsync(() => data.extrasStore.setMyPlayerId(alex.id));
      await pump(
        tester,
        PlayerPage(
          viewModel: PlayerViewModel(data.playersStore)..setPlayer(blake),
          statisticsViewModel: data.viewModel,
          extrasStore: data.extrasStore,
        ),
      );
      Future<void> open(String title) async {
        await tester.tap(find.widgetWithText(Tab, title));
        await tester.pumpAndSettle();
      }

      await tester.enterText(find.byType(TextFormField).first, 'Blake 2');
      await open(AppText.playerTabStats);
      expect(find.text(AppText.playerStatsOverallSectionTitle), findsOneWidget);
      expect(find.text(AppText.playerStatsGamesSectionTitle), findsNothing);
      await tester.tap(find.text(AppText.playerStatsOnThisPhone));
      await tester.pumpAndSettle();
      await open(AppText.playerTabGames);
      expect(find.text(AppText.playerStatsGamesSectionTitle), findsOneWidget);
      expect(
        tester
            .widget<PlayerProfileStatisticsSection>(find.byType(PlayerProfileStatisticsSection))
            .opponent,
        isNull,
      );
      await open(AppText.playerTabRivals);
      expect(find.text(AppText.playerStatsHeadToHeadSectionTitle), findsOneWidget);
      await open(AppText.playerTabActivity);
      expect(find.text(AppText.playerStatsPlaysPerYearSectionTitle), findsOneWidget);
      await open(AppText.playerTabProfile);
      expect(find.widgetWithText(TextFormField, 'Blake 2'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('WHEN adding somebody new THEN there are no tabs', (tester) async {
      await pump(
        tester,
        PlayerPage(
          viewModel: PlayerViewModel(data.playersStore)..setPlayer(null),
          statisticsViewModel: data.viewModel,
          extrasStore: data.extrasStore,
        ),
      );
      expect(find.byType(Tab), findsNothing);
      expect(find.text(AppText.playerPageCreatePlayerButtonText), findsOneWidget);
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
