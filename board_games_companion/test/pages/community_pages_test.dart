import 'package:board_games_companion/common/app_text.dart';
import 'package:board_games_companion/common/app_theme.dart';
import 'package:board_games_companion/models/games_layout.dart';
import 'package:board_games_companion/pages/community/community_details_page.dart';
import 'package:board_games_companion/pages/community/community_page.dart';
import 'package:board_games_companion/pages/community/game_table_form_page.dart';
import 'package:board_games_companion/pages/community/game_table_page.dart';
import 'package:board_games_companion/widgets/board_games/board_game_tile.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../mocks/app_fonts.dart';
import '../mocks/fake_community_server.dart';
import '../mocks/player_statistics_test_data.dart';

void main() {
  late FakeCommunityServer server;
  late List<RouteSettings> pushedRoutes;

  setUpAll(() => loadAppFonts());

  setUp(() {
    gamesLayout.value = GamesLayout.photos;
    server = FakeCommunityServer();
    pushedRoutes = [];
  });

  /// The session is kept in a real file, which needs real time.
  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 15; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 40)));
      await tester.pump(const Duration(milliseconds: 300));
    }
  }

  Future<void> pump(WidgetTester tester, Widget page) async {
    tester.view
      ..physicalSize = const Size(360, 2400)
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
    await settle(tester);
  }

  Future<void> signIn(WidgetTester tester) => tester.runAsync(() async {
        await server.store.signIn('a@b.c', 'password');
        await server.store.loadCommunity(FakeCommunityServer.communityId);
      });

  testWidgets('GIVEN no account WHEN signing up THEN a username is needed first', (tester) async {
    server.hasProfile = false;
    await pump(tester, CommunityPage(store: server.store));
    await tester.enterText(find.byType(TextField).first, 'alex@example.com');
    await tester.enterText(find.byType(TextField).last, 'short');
    await tester.tap(find.text(AppText.communitySignUp).last);
    await settle(tester);
    expect(server.requests, isEmpty);

    await tester.enterText(find.byType(TextField).last, 'long enough');
    await tester.tap(find.text(AppText.communitySignUp).last);
    await settle(tester);
    expect(find.text(AppText.communityUsernameHint), findsOneWidget);

    server.hasProfile = true;
    await tester.enterText(find.byType(TextField), 'alex');
    await tester.tap(find.text(AppText.communitySave));
    await settle(tester);
    expect(server.parametersOf('create_profile'), {'p_username': 'alex'});
    expect(find.text('TNDice'), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets('GIVEN invitations WHEN accepting one THEN the server is told', (tester) async {
    await signIn(tester);
    await pump(tester, CommunityPage(store: server.store));
    expect(find.text('Sunday Players'), findsOneWidget);
    await tester.tap(find.text(AppText.communityAccept).first);
    await settle(tester);
    expect(server.parametersOf('answer_invite'), {'p_community': 'other', 'p_accept': true});
    expect(tester.takeException(), isNull);
  });

  testWidgets('GIVEN the games of the community WHEN filtering THEN they can be planned',
      (tester) async {
    await signIn(tester);
    await pump(
      tester,
      CommunityDetailsPage(store: server.store, communityId: FakeCommunityServer.communityId),
    );
    expect(find.text('Azul'), findsOneWidget);
    await tester.tap(find.text(AppText.communityGames));
    await settle(tester);
    expect(find.text('Games: 3'), findsOneWidget);
    await tester.tap(find.text(AppText.communityNotMine));
    await settle(tester);
    expect(find.text('Games: 2'), findsOneWidget);
    expect(find.byType(BoardGameTile), findsNWidgets(2));
    expect(find.textContaining('blake'), findsOneWidget);

    await tester.tap(find.text(AppText.gamesLayoutPhotos));
    await settle(tester);
    await tester.tap(find.text(AppText.gamesLayoutList));
    await settle(tester);
    expect(find.byType(BoardGameTile), findsNothing);
    expect(gamesLayout.value, GamesLayout.list);

    await tester.tap(find.text(AppText.gamesLayoutList));
    await settle(tester);
    await tester.tap(find.text(AppText.gamesLayoutSmallPhotos));
    await settle(tester);
    expect(find.byType(BoardGameTile), findsNWidgets(2));
    await tester.tap(find.text('Azul'));
    await settle(tester);
    final arguments = pushedRoutes.single.arguments! as GameTableFormArguments;
    expect(arguments.game!.name, 'Azul');
    expect(tester.takeException(), isNull);
  });

  testWidgets('GIVEN members WHEN opening them THEN the owner sees the code', (tester) async {
    await signIn(tester);
    await pump(
      tester,
      CommunityDetailsPage(store: server.store, communityId: FakeCommunityServer.communityId),
    );
    await tester.tap(find.text(AppText.communityMembers));
    await settle(tester);
    expect(find.text('A1B2C3D4E5'), findsOneWidget);
    expect(find.text(AppText.communityDelete), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('GIVEN a new table WHEN saving it THEN the choices are sent', (tester) async {
    await signIn(tester);
    await pump(
      tester,
      GameTableFormPage(
        store: server.store,
        arguments: GameTableFormArguments(
          communityId: FakeCommunityServer.communityId,
          game: server.store.details(FakeCommunityServer.communityId)!.games.first,
        ),
      ),
    );
    await tester.tap(find.text(AppText.tableClosed));
    await tester.tap(find.text('blake'));
    await settle(tester);
    await tester.tap(find.text(AppText.communitySave));
    await settle(tester);
    final saved = server.parametersOf('save_table')!;
    expect(saved['p_game_name'], 'Azul');
    expect(saved['p_seats'], 4);
    expect(saved['p_visibility'], 'closed');
    expect(server.parametersOf('invite_to_table')!['p_users'], [FakeCommunityServer.blakeId]);
    expect(tester.takeException(), isNull);
  });

  testWidgets('GIVEN tables WHEN opening them THEN only the possible answers are shown',
      (tester) async {
    await signIn(tester);
    final data = PlayerStatisticsTestData();
    GameTablePage page(String tableId) => GameTablePage(
          key: ValueKey(tableId),
          store: server.store,
          boardGamesStore: data.boardGamesStore,
          playersStore: data.playersStore,
          tableId: tableId,
        );
    await pump(tester, page('open'));
    await tester.tap(find.text(AppText.tableJoin));
    await settle(tester);
    expect(server.parametersOf('join_table'), {'p_table': 'open'});
    expect(find.text(AppText.tableCancel), findsNothing);

    await pump(tester, page('invited'));
    expect(find.text(AppText.tableJoin), findsOneWidget);
    expect(find.text(AppText.tableDecline), findsOneWidget);

    await pump(tester, page('mine'));
    expect(find.text(AppText.tableJoin), findsNothing);
    expect(find.text(AppText.tableCancel), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
