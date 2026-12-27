import 'package:board_games_companion/common/app_text.dart';
import 'package:board_games_companion/common/app_theme.dart';
import 'package:board_games_companion/models/hive/board_game_details.dart';
import 'package:board_games_companion/models/hive/player.dart';
import 'package:board_games_companion/models/hive/playthrough.dart';
import 'package:board_games_companion/pages/bgg_sync/bgg_export_page.dart';
import 'package:board_games_companion/pages/bgg_sync/bgg_import_page.dart';
import 'package:board_games_companion/services/bgg_import_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobx/mobx.dart' show ObservableList, ObservableMap;
import 'package:mocktail/mocktail.dart';

import '../mocks/app_fonts.dart';
import '../mocks/bgg_test_data.dart';
import '../mocks/player_statistics_test_data.dart';

void main() {
  const alex = PlayerStatisticsTestData.alex;
  const blake = PlayerStatisticsTestData.blake;
  late PlayerStatisticsTestData data;
  late Map<String, BoardGameDetails> boardGames;

  setUpAll(() async {
    await loadAppFonts();
    registerFallbackValue(const BoardGameDetails(id: '', name: ''));
  });

  setUp(() {
    data = PlayerStatisticsTestData();
    boardGames = {for (final game in PlayerStatisticsTestData.boardGames) game.id: game};
    when(() => data.boardGamesStore.allBoardGamesMap)
        .thenAnswer((_) => ObservableMap.of(boardGames));
    when(() => data.boardGamesStore.addOrUpdateBoardGame(any())).thenAnswer((invocation) async {
      final game = invocation.positionalArguments.single as BoardGameDetails;
      boardGames[game.id] = game;
    });
    when(() => data.playthroughsStore.createPlaythrough(any(), any(), any(), any(), any(),
        bggPlayId: any(named: 'bggPlayId'))).thenAnswer((invocation) async => Playthrough(
          id: 'new',
          boardGameId: invocation.positionalArguments.first as String,
          playerIds: const [],
          scoreIds: const [],
          startDate: DateTime(2020),
        ));
  });

  Future<void> pump(WidgetTester tester, Widget page) async {
    await tester.runAsync(() async {
      await tester.pumpWidget(MaterialApp(theme: AppTheme.theme, home: page));
      await Future<void>.delayed(const Duration(milliseconds: 200));
    });
    await tester.pump();
  }

  BggImportPage importPage() => BggImportPage(
        player: blake,
        syncService: bggSyncService(friendPlaysXml),
        importService: BggImportService(
          data.playersStore,
          data.playthroughsStore,
          data.boardGamesStore,
          data.expansionsService,
        ),
        expansionsService: data.expansionsService,
        extrasStore: data.extrasStore,
        playersStore: data.playersStore,
        playthroughsStore: data.playthroughsStore,
      );

  testWidgets('GIVEN no player marked as me WHEN importing THEN it is asked for', (tester) async {
    await pump(tester, importPage());
    expect(find.text(AppText.bggImportPickMe), findsOneWidget);
  });

  testWidgets(
      'GIVEN plays of a friend '
      'WHEN importing them '
      'THEN only the one with me goes to my history', (tester) async {
    await tester.runAsync(() => data.extrasStore.setMyPlayerId(alex.id));
    await pump(tester, importPage());
    verifyNever(() => data.playthroughsStore.createPlaythrough(any(), any(), any(), any(), any(),
        bggPlayId: any(named: 'bggPlayId')));

    await tester.runAsync(() async {
      await tester.tap(find.text(AppText.bggImportButton));
      await Future<void>.delayed(const Duration(milliseconds: 200));
    });
    await tester.pump();

    final players = verify(() => data.playthroughsStore.createPlaythrough(
        '224517', captureAny(), any(), any(), any(), bggPlayId: 1)).captured.single as List<Player>;
    expect(players.map((player) => player.id), [blake.id, alex.id]);
    expect(data.extrasStore.elsewherePlays(blake.id).map((play) => play.id), [2, 3]);
    expect(find.text('1 plays added to your history.'), findsOneWidget);
  });

  testWidgets('GIVEN owned games WHEN comparing with BGG THEN the missing ones are listed',
      (tester) async {
    await tester.runAsync(() => data.extrasStore.setMyPlayerId(alex.id));
    when(() => data.boardGamesStore.allBoardGames).thenReturn(ObservableList.of(const [
      BoardGameDetails(id: '1', name: 'On both', isOwned: true),
      BoardGameDetails(id: '2', name: 'Only in the app', isOwned: true),
      BoardGameDetails(id: '3', name: 'Not owned'),
      BoardGameDetails(id: 'made-up', name: 'Made up', isOwned: true),
    ]));
    await pump(
      tester,
      BggExportPage(
        syncService: bggSyncService(
          friendPlaysXml,
          ownedXml: '<items><item objectid="1"/></items>',
        ),
        expansionsService: data.expansionsService,
        extrasStore: data.extrasStore,
        playersStore: data.playersStore,
        playthroughsStore: data.playthroughsStore,
        scoresStore: data.scoresStore,
        boardGamesStore: data.boardGamesStore,
      ),
    );
    expect(find.text('Only in the app'), findsOneWidget);
    expect(find.text('On both'), findsNothing);
    expect(find.text('Not owned'), findsNothing);
    expect(find.text('Made up'), findsNothing);
  });
}
