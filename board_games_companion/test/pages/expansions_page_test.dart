import 'package:board_games_companion/common/app_text.dart';
import 'package:board_games_companion/common/app_theme.dart';
import 'package:board_games_companion/models/hive/board_game_details.dart';
import 'package:board_games_companion/models/results/bgg_search_result.dart';
import 'package:board_games_companion/models/results/board_game_creation_result.dart';
import 'package:board_games_companion/pages/create_board_game/create_board_game_page.dart';
import 'package:board_games_companion/pages/expansions/expansions_page.dart';
import 'package:board_games_companion/widgets/search/bgg_search.dart';
import 'package:board_games_companion/widgets/search/board_game_search_error.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../mocks/app_fonts.dart';
import '../mocks/expansions_test_data.dart';

void main() {
  setUpAll(() => loadAppFonts());

  testWidgets('GIVEN a new expansion WHEN adding it THEN it is linked to the picked base game',
      (tester) async {
    final data = ExpansionsTestData();
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.theme,
      home: ExpansionsPage(
        expansionsService: data.expansionsService,
        boardGamesStore: data.boardGamesStore,
      ),
      onGenerateRoute: (settings) {
        expect(settings.name, CreateBoardGamePage.pageRoute);
        return MaterialPageRoute<GameCreationResult>(
          settings: settings,
          builder: (context) => TextButton(
            onPressed: () {
              data.boardGames['new'] =
                  const BoardGameDetails(id: 'new', name: 'Another: Winter', isOwned: true);
              Navigator.pop(
                context,
                const GameCreationResult.saveSuccess(
                  boardGameId: 'new',
                  boardGameName: 'Another: Winter',
                ),
              );
            },
            child: const Text('create'),
          ),
        );
      },
    ));
    await tester.tap(find.text(AppText.expansionsAddNew));
    await tester.pumpAndSettle();
    await tester.tap(find.text('create'));
    await tester.pumpAndSettle();
    await tester.runAsync(() async {
      await tester.tap(find.text('Another'));
      await Future<void>.delayed(const Duration(milliseconds: 200));
    });
    await tester.pumpAndSettle();

    expect(data.boardGames['new']!.isExpansion, isTrue);
    expect(data.expansionsService.baseGameOf('new')?.id, '5');
  });

  testWidgets('GIVEN no access to BGG WHEN searching online THEN a game can still be created',
      (tester) async {
    BggSearchResult? result;
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.theme,
      home: Builder(
        builder: (context) => TextButton(
          onPressed: () async => result = await showSearch<BggSearchResult?>(
            context: context,
            query: 'Winter',
            delegate: BggSearch(
              searchHistory: const [],
              sortByOptions: const [],
              searchResultsStream: Stream.error(const BoardGameSearchError.generic()),
              onResultAction: (_, __) async {},
              onSortyByUpdate: (_) {},
              onQueryChanged: (_) {},
            ),
          ),
          child: const Text('search'),
        ),
      ),
    ));
    await tester.tap(find.text('search'));
    await tester.pumpAndSettle();
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();
    await tester.tap(find.text(AppText.searchBoardGamesCreateGame));
    await tester.pumpAndSettle();
    expect(result, const BggSearchResult.createGame(boardGameName: 'Winter'));
  });
}
