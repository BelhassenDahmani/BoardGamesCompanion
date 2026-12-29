import 'package:board_games_companion/widgets/player/owner_widgets.dart';
import 'package:board_games_companion/common/app_text.dart';
import 'package:board_games_companion/common/app_theme.dart';
import 'package:board_games_companion/models/expansions_visibility.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../mocks/app_fonts.dart';
import '../mocks/collections_page_test_data.dart';
import '../mocks/expansions_test_data.dart';
import 'package:board_games_companion/widgets/player_statistics/player_statistics_row.dart';
import 'package:board_games_companion/widgets/board_games/games_sliver.dart';
import 'package:board_games_companion/models/hive/player.dart';
import 'package:board_games_companion/models/games_layout.dart';

void main() {
  late ExpansionsTestData data;

  setUpAll(() => loadAppFonts());
  setUp(() {
    data = ExpansionsTestData();
    expansionsVisibility.value = ExpansionsVisibility.hidden;
    gamesLayout.value = GamesLayout.photos;
  });

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 300));
    }
  }

  Future<void> pump(WidgetTester tester, {List<Player> players = const []}) async {
    tester.view
      ..physicalSize = const Size(360, 1600)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.theme,
      home: Scaffold(body: createCollectionsPage(data, players: players)),
    ));
    await settle(tester);
  }

  Future<void> choose(WidgetTester tester, String from, String to) async {
    // The filters come before the games
    await tester.tap(find.text(from).first);
    await settle(tester);
    await tester.tap(find.text(to).last);
    await settle(tester);
  }

  testWidgets('GIVEN expansions WHEN opening the games THEN only their number is shown',
      (tester) async {
    await pump(tester);
    expect(find.text('Settlers'), findsOneWidget);
    expect(find.text('Another'), findsOneWidget);
    expect(find.text('+1'), findsOneWidget);
    expect(find.text('Settlers: Seafarers'), findsNothing);
    expect(find.text('Another: Promo'), findsNothing);

    // Looking for one by its name still finds it
    await tester.enterText(find.byType(TextField), 'seafarers');
    await settle(tester);
    expect(find.text('Settlers: Seafarers'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('GIVEN the games WHEN changing the layout THEN they become rows', (tester) async {
    await pump(tester);
    for (final (from, to) in const [
      (AppText.gamesLayoutPhotos, AppText.gamesLayoutSmallPhotos),
      (AppText.gamesLayoutSmallPhotos, AppText.gamesLayoutList),
    ]) {
      await choose(tester, from, to);
      expect(find.byType(PlayerStatisticsRow), findsNWidgets(2));
      expect(find.text('+1'), findsOneWidget);
    }
    expect(find.byType(GamePhoto), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('GIVEN games of friends WHEN picking their owners THEN they can be filtered',
      (tester) async {
    for (final id in ['1', '5']) {
      data.boardGames[id] = data.boardGames[id]!.copyWith(isOwned: false, isFriends: true);
    }
    await pump(
      tester,
      players: const [Player(id: 'sami', name: 'Sami'), Player(id: 'ines', name: 'Ines')],
    );
    await tester.tap(find.text(AppText.friendsCollectionToggleButtonText));
    await settle(tester);
    expect(find.text(AppText.ownersUnknown), findsNWidgets(2));

    await tester.longPress(find.text('Settlers'));
    await settle(tester);
    await tester.tap(find.text('Sami'));
    await settle(tester);
    await tester.runAsync(() async {
      await tester.tap(find.text(AppText.ok));
      await Future<void>.delayed(const Duration(milliseconds: 100));
    });
    await settle(tester);
    final line = find.byWidgetPredicate((widget) => widget is OwnersLine && widget.owners.isNotEmpty);
    expect(find.descendant(of: line, matching: find.text('Sami')), findsOneWidget);
    expect(find.descendant(of: line, matching: find.byType(OwnerAvatar)), findsOneWidget);

    await choose(tester, AppText.ownersByGame, AppText.ownersByFriend);
    expect(find.text('Sami (1)'), findsOneWidget);
    expect(find.text('${AppText.ownersUnknown} (1)'), findsOneWidget);
    for (final (from, to) in const [
      (AppText.gamesLayoutPhotos, AppText.gamesLayoutSmallPhotos),
      (AppText.gamesLayoutSmallPhotos, AppText.gamesLayoutPhotos),
    ]) {
      await choose(tester, from, to);
      expect(find.byType(OwnerAvatar), findsOneWidget);
    }
    await choose(tester, AppText.ownersByFriend, AppText.ownersByGame);
    expect(data.extrasStore.gameOwners, {
      '1': ['sami'],
    });

    await choose(tester, AppText.ownersAnyone, 'Sami');
    expect(find.text('Settlers'), findsOneWidget);
    expect(find.text('Another'), findsNothing);
    await choose(tester, 'Sami', AppText.ownersUnknown);
    expect(find.text('Settlers'), findsNothing);
    expect(find.text('Another'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('GIVEN the filter WHEN changing it THEN expansions are added or alone',
      (tester) async {
    await pump(tester);
    await choose(tester, AppText.expansionsHidden, AppText.expansionsShown);
    expect(find.text('Settlers: Seafarers'), findsOneWidget);
    expect(find.text('Settlers'), findsOneWidget);

    await choose(tester, AppText.expansionsShown, 'Only expansions (2)');
    expect(find.text('Settlers: Seafarers'), findsOneWidget);
    expect(find.text('Another: Promo'), findsOneWidget);
    expect(find.text('Settlers'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('GIVEN a game that BGG has not described WHEN it is an expansion THEN it is hidden',
      (tester) async {
    data.boardGames['2'] = data.boardGames['2']!.copyWith(isExpansion: null);
    // And one that the user has put with another game
    await tester.runAsync(() => data.extrasStore.setBaseGameId('5', '1'));
    await pump(tester);
    expect(find.text('Settlers'), findsOneWidget);
    expect(find.text('Settlers: Seafarers'), findsNothing);
    expect(find.text('Another'), findsNothing);
    expect(find.text('+2'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
