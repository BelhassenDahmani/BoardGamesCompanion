import 'package:board_games_companion/common/app_text.dart';
import 'package:board_games_companion/common/app_theme.dart';
import 'package:board_games_companion/models/navigation/play_now_arguments.dart';
import 'package:board_games_companion/pages/game_suggestions/game_suggestions_page.dart';
import 'package:board_games_companion/pages/period_review/period_review_tab.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../mocks/app_fonts.dart';
import '../mocks/player_statistics_test_data.dart';
import 'package:board_games_companion/widgets/board_games/games_sliver.dart';
import 'package:board_games_companion/widgets/board_games/game_spinner.dart';
import 'package:board_games_companion/pages/game_suggestions/game_spinner_game_selected_dialog.dart';

void main() {
  late PlayerStatisticsTestData data;
  late List<RouteSettings> pushedRoutes;

  setUpAll(() => loadAppFonts());

  setUp(() {
    data = PlayerStatisticsTestData()..ownAllGames();
    pushedRoutes = [];
  });

  Future<void> pump(WidgetTester tester, Widget page) async {
    tester.view
      ..physicalSize = const Size(360, 2600)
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

  testWidgets('GIVEN people at the table WHEN picking a game THEN it opens with them selected',
      (tester) async {
    await pump(
      tester,
      GameSuggestionsPage(
        boardGamesStore: data.boardGamesStore,
        playthroughsStore: data.playthroughsStore,
        playersStore: data.playersStore,
        extrasStore: data.extrasStore,
        expansionsService: data.expansionsService,
      ),
    );
    await tester.tap(find.text('Alex'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Casey'));
    await tester.pumpAndSettle();
    expect(find.text('Games that fit: 4'), findsOneWidget);

    await tester.tap(find.text(AppText.sharedGamesApart));
    await tester.pumpAndSettle();
    expect(find.text('Games that fit: 1'), findsOneWidget);
    // Both ways of choosing follow the same filters
    expect(find.byType(GamesSliver), findsOneWidget);
    expect(find.byType(GameSpinner), findsNothing);
    await tester.tap(find.text(AppText.suggestionsRandomTab));
    await tester.pumpAndSettle();
    expect(find.byType(GamesSliver), findsNothing);
    expect(find.text('Games that fit: 1'), findsOneWidget);

    Future<void> waitForGame() async {
      await tester.pumpAndSettle();
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pumpAndSettle();
      expect(find.byType(GameSpinnerGameSelectedDialog), findsOneWidget);
    }

    await tester.tap(find.text(AppText.playsPageGameSpinnerSpinButtonText));
    await waitForGame();
    // The wheel turns again by itself
    await tester.tap(find.text(AppText.playsPageGameSpinnerSelectedGameSpinAgainButtonText));
    await waitForGame();
    await tester.tap(find.text(AppText.playsPageGameSpinnerSelectedGamePlayButtonText));
    await tester.pumpAndSettle();

    final arguments = pushedRoutes.single.arguments! as PlayNowArguments;
    expect(arguments.boardGame.id, 'unplayed');
    expect(arguments.players.map((player) => player.id), ['alex', 'casey']);
    expect(tester.takeException(), isNull);
  });

  testWidgets('GIVEN plays WHEN opening the recap THEN it fits everyone and one player',
      (tester) async {
    await pump(tester, Scaffold(body: PeriodReviewTab(viewModel: data.viewModel)));
    expect(find.text(AppText.reviewHighlights), findsOneWidget);
    expect(find.text(AppText.reviewPlayers), findsOneWidget);
    await tester.tap(find.text(AppText.reviewEveryone).first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Alex'));
    await tester.pumpAndSettle();
    expect(find.text(AppText.reviewWinStreak), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
