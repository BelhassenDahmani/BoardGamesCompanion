import 'package:board_games_companion/models/navigation/play_now_arguments.dart';
import 'package:board_games_companion/pages/playthroughs/pick_game_page.dart';
import 'package:board_games_companion/models/hive/score.dart';
import 'package:board_games_companion/models/hive/playthrough_note.dart';
import 'package:board_games_companion/common/enums/playthrough_status.dart';
import 'package:board_games_companion/models/hive/playthrough.dart';
import 'package:board_games_companion/utilities/shared_plays_converter.dart';
import 'package:board_games_companion/stores/playthroughs_store.dart';
import 'package:board_games_companion/stores/community_store.dart';
import 'package:board_games_companion/pages/player_statistics/player_statistics_view_model.dart';
import 'package:board_games_companion/pages/player_statistics/play_details_page.dart';
import 'package:board_games_companion/pages/edit_playthrough/edit_playthrough_page.dart';
import 'package:board_games_companion/models/play_stats_filter.dart';
import 'package:board_games_companion/models/navigation/edit_playthrough_page_arguments.dart';
import 'package:board_games_companion/widgets/common/bgc_search_field.dart';
import 'package:board_games_companion/widgets/player_statistics/player_statistics_row.dart';
import 'package:board_games_companion/stores/community_plays_store.dart';
import 'package:board_games_companion/pages/community/community_header.dart';
import 'package:board_games_companion/pages/community/game_statistics_page.dart';
import 'package:board_games_companion/pages/community/community_widgets.dart';
import 'package:mobx/mobx.dart' show ObservableList, ObservableMap;
import 'package:board_games_companion/stores/board_games_store.dart';
import 'package:board_games_companion/pages/collections/game_owners_row.dart';
import 'package:board_games_companion/injectable.dart';
import 'package:board_games_companion/pages/collections/all_crowns.dart';
import 'package:board_games_companion/pages/player_statistics/player_plays_page.dart';
import 'package:board_games_companion/models/navigation/player_statistics_page_arguments.dart';
import 'package:board_games_companion/stores/game_owners_store.dart';
import 'package:board_games_companion/pages/collections/owner_proposals_page.dart';
import 'package:board_games_companion/models/hive/board_game_details.dart';
import 'package:board_games_companion/common/app_icons.dart';
import 'package:board_games_companion/common/app_text.dart';
import 'package:board_games_companion/common/app_theme.dart';
import 'package:board_games_companion/models/community/community_models.dart';
import 'package:board_games_companion/models/games_layout.dart';
import 'package:board_games_companion/models/hive/player.dart';
import 'package:board_games_companion/models/home_community.dart';
import 'package:board_games_companion/models/result.dart';
import 'package:board_games_companion/pages/community/champion_widgets.dart';
import 'package:board_games_companion/pages/community/community_details_page.dart';
import 'package:board_games_companion/pages/community/community_page.dart';
import 'package:board_games_companion/pages/community/community_photo_view.dart';
import 'package:board_games_companion/pages/community/community_suggestion.dart';
import 'package:board_games_companion/pages/community/game_table_form_page.dart';
import 'package:board_games_companion/pages/community/game_table_page.dart';
import 'package:board_games_companion/pages/community/game_table_row.dart';
import 'package:board_games_companion/pages/community/member_statistics_page.dart';
import 'package:board_games_companion/pages/community/seats_view.dart';
import 'package:board_games_companion/pages/community/table_vote_page.dart';
import 'package:board_games_companion/pages/profile/profile_page.dart';
import 'package:board_games_companion/pages/settings/bgg_section.dart';
import 'package:board_games_companion/widgets/board_games/board_game_tile.dart';
import 'package:board_games_companion/widgets/board_games/games_sliver.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' show Response;
import 'package:mocktail/mocktail.dart';

import '../mocks/expansions_test_data.dart';
import '../mocks/collections_page_test_data.dart';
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
    for (var i = 0; i < 30; i++) {
      // Files and answers of the server take real time, and more of it on a busy machine
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 80)));
      await tester.pump(const Duration(milliseconds: 120));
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

  Future<void> openTab(WidgetTester tester, String title) async {
    await tester.ensureVisible(find.widgetWithText(Tab, title));
    await tester.pump(const Duration(milliseconds: 500));
    await tester.tap(find.widgetWithText(Tab, title));
  }

  Future<void> openFilters(WidgetTester tester) async {
    await tester.tap(find.byTooltip(AppText.filtersTitle));
    await settle(tester);
  }

  testWidgets('GIVEN no account WHEN signing up THEN a username is needed first', (tester) async {
    server.hasProfile = false;
    await pump(tester, CommunityPage(
        store: server.store,
        playsStore: server.playsStore,
        mediaStore: server.mediaStore,
      ));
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
    await pump(tester, CommunityPage(
        store: server.store,
        playsStore: server.playsStore,
        mediaStore: server.mediaStore,
      ));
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
      CommunityDetailsPage(
        store: server.store,
        playsStore: server.playsStore,
        mediaStore: server.mediaStore,
        communityId: FakeCommunityServer.communityId,
      ),
    );
    // The games come first
    expect(find.text('Games: 3'), findsOneWidget);
    await openFilters(tester);
    await tester.tap(find.text(AppText.communityNotMine));
    await settle(tester);
    expect(find.text('Games: 2'), findsOneWidget);
    expect(find.byType(BoardGameTile), findsNWidgets(2));
    expect(find.textContaining('blake'), findsOneWidget);

    await tester.tap(find.widgetWithText(GamesLayoutMenu, AppText.gamesLayoutPhotos));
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
    await tester.tap(find.text(AppText.communityNewTable));
    await settle(tester);
    final arguments = pushedRoutes.single.arguments! as GameTableFormArguments;
    expect(arguments.game!.name, 'Azul');
    expect(tester.takeException(), isNull);
  });

  testWidgets('GIVEN my community WHEN opening its settings THEN the owner sees the code', (tester) async {
    await signIn(tester);
    await pump(
      tester,
      CommunityDetailsPage(
        store: server.store,
        playsStore: server.playsStore,
        mediaStore: server.mediaStore,
        communityId: FakeCommunityServer.communityId,
      ),
    );
    await openTab(tester, AppText.communityMembers);
    await settle(tester);
    expect(find.text('A1B2C3D4E5'), findsNothing);
    await tester.tap(find.byTooltip(AppText.communitySettings));
    await settle(tester);
    expect(find.text('A1B2C3D4E5'), findsOneWidget);
    expect(find.text(AppText.communityDelete), findsNWidgets(2));
    expect(find.text(AppText.sharingMembers), findsOneWidget);
    await tester.tap(find.text(AppText.sharingNothing));
    await settle(tester);
    expect(server.parametersOf('set_shares_plays'), {
      'p_community': FakeCommunityServer.communityId,
      'p_shares': false,
    });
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
        ownersStore: server.ownersStore,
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
          playsStore: server.playsStore,
          mediaStore: server.mediaStore,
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

  CommunityDetailsPage details() => CommunityDetailsPage(
        store: server.store,
        playsStore: server.playsStore,
        mediaStore: server.mediaStore,
        communityId: FakeCommunityServer.communityId,
      );

  GameTablePage tablePage(String tableId) => GameTablePage(
        store: server.store,
        playsStore: server.playsStore,
        mediaStore: server.mediaStore,
        boardGamesStore: server.data.boardGamesStore,
        playersStore: server.data.playersStore,
        tableId: tableId,
        ownersStore: server.ownersStore,
      );

  testWidgets('GIVEN my token WHEN sharing it THEN the community gets it', (tester) async {
    await signIn(tester);
    await pump(
      tester,
      Scaffold(
        body: BggSection(
          tokenService: server.tokenService,
          tokenStore: server.tokenStore,
          extrasStore: server.data.extrasStore,
          playersStore: server.data.playersStore,
        ),
      ),
    );
    expect(find.byType(Switch), findsNothing);
    expect(find.text(AppText.settingsBggWhat.first), findsNothing);
    await tester.tap(find.text(AppText.settingsBggWhatTitle));
    await tester.tap(find.text(AppText.settingsBggHowTitle));
    await settle(tester);
    expect(find.text(AppText.settingsBggWhat.first), findsOneWidget);
    expect(find.text(AppText.settingsBggHow.last), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'my-token');
    await tester.tap(find.text(AppText.settingsBggTokenSave));
    await settle(tester);
    expect(find.text(AppText.settingsBggTokenSaved), findsOneWidget);
    await tester.tap(find.byType(Switch));
    await settle(tester);
    expect(server.parametersOf('share_token'), {
      'p_community': FakeCommunityServer.communityId,
      'p_token': 'my-token',
    });
    expect(tester.widget<Switch>(find.byType(Switch)).value, isTrue);
    expect(tester.takeException(), isNull);
  });

  testWidgets('GIVEN a vote WHEN tapping a date THEN the vote is sent', (tester) async {
    await signIn(tester);
    await pump(tester, tablePage('open'));
    expect(find.text(AppText.tableVoteDate), findsOneWidget);
    expect(find.text(AppText.tableVoteEnd), findsNothing);
    await tester.tap(find.text(AppText.tableVoteNobody));
    await settle(tester);
    expect(server.parametersOf('vote_for'), {'p_option': 'd2', 'p_is_for': true});
    expect(tester.takeException(), isNull);
  });

  testWidgets('GIVEN a vote of somebody else WHEN proposing a game THEN it is sent',
      (tester) async {
    server.hasProposal = true;
    await signIn(tester);
    await pump(tester, tablePage('invited'));
    expect(find.textContaining('Proposed by casey'), findsOneWidget);
    // Nobody else has voted for my own one
    expect(find.byTooltip('Remove Inis'), findsOneWidget);
    expect(find.byTooltip('Remove Root'), findsNothing);

    await tester.tap(find.text(AppText.tableProposeGame));
    await settle(tester);
    await tester.tap(find.text(AppText.tableVoteAddOtherGame));
    await settle(tester);
    await tester.enterText(find.byType(TextField), 'root');
    await tester.tap(find.text(AppText.ok));
    await settle(tester);
    expect(find.text(AppText.tableVoteAlreadyThere), findsOneWidget);
    expect(server.parametersOf('propose_option'), isNull);

    await tester.tap(find.text(AppText.tableProposeGame));
    await settle(tester);
    await tester.tap(find.text(AppText.tableVoteAddOtherGame));
    await settle(tester);
    await tester.enterText(find.byType(TextField), 'Ark Nova');
    await tester.tap(find.text(AppText.ok));
    await settle(tester);
    expect(server.parametersOf('propose_option'), {
      'p_table': 'invited',
      'p_kind': 'game',
      'p_starts_at': null,
      'p_game_id': null,
      'p_game_name': 'Ark Nova',
    });

    await tester.tap(find.byTooltip('Remove Inis'));
    await settle(tester);
    expect(server.parametersOf('withdraw_option'), {'p_option': 'p2'});
    expect(tester.takeException(), isNull);
  });

  testWidgets('GIVEN my table WHEN picking the winner THEN the seats fit the game',
      (tester) async {
    await signIn(tester);
    await pump(tester, tablePage('mine'));
    // Nobody votes for the date yet
    expect(find.text(AppText.tableVoteLetVoteDate), findsOneWidget);
    expect(find.text(AppText.tableVoteLetVoteGame), findsNothing);
    await tester.tap(find.text(AppText.tableVoteEnd));
    await settle(tester);
    await tester.tap(
      find.descendant(of: find.byType(AlertDialog), matching: find.text('Duel')),
    );
    await settle(tester);
    expect(server.parametersOf('choose_option'), {'p_option': 'g2', 'p_max_seats': 2});
    expect(tester.takeException(), isNull);
  });

  testWidgets('GIVEN the options WHEN changing them THEN the new ones are sent', (tester) async {
    await signIn(tester);
    await pump(
      tester,
      TableVotePage(
        store: server.store,
        table: server.store.table('mine')!,
        kind: TableVoteKind.game,
      ),
    );
    Future<void> type(String name) async {
      await tester.tap(find.text(AppText.tableVoteAddOtherGame));
      await settle(tester);
      await tester.enterText(find.byType(TextField), name);
      await tester.tap(find.text(AppText.ok));
      await settle(tester);
    }

    await type('brass');
    expect(find.text(AppText.tableVoteAlreadyThere), findsOneWidget);
    await tester.tap(find.byTooltip('Remove Brass'));
    await settle(tester);
    await tester.tap(find.text(AppText.communitySave));
    await settle(tester);
    expect(server.parametersOf('set_table_options'), isNull);
    await type('Azul');
    await tester.tap(find.text(AppText.communitySave));
    await settle(tester);
    expect(server.parametersOf('set_table_options'), {
      'p_table': 'mine',
      'p_kind': 'game',
      'p_options': [
        {'game_id': null, 'game_name': 'Duel'},
        {'game_id': null, 'game_name': 'Azul'},
      ],
    });
  });

  testWidgets('GIVEN tables WHEN filtering by vote THEN only those with one are left',
      (tester) async {
    await signIn(tester);
    await pump(tester, details());
    await openTab(tester, AppText.communityTables);
    await settle(tester);
    expect(find.byType(GameTableRow), findsNWidgets(3));
    await openFilters(tester);
    await tester.tap(find.text(AppText.tableVoteFilter));
    await settle(tester);
    expect(find.byType(GameTableRow), findsNWidgets(2));
  });

  testWidgets('GIVEN a server without votes WHEN loading THEN the tables are still there',
      (tester) async {
    server.answers['/rest/v1/table_options'] = Response('{"code":"PGRST205"}', 404);
    await signIn(tester);
    await pump(tester, tablePage('mine'));
    expect(find.text(AppText.tableVoteLetVoteGame), findsOneWidget);
  });

  testWidgets('GIVEN a forgotten password WHEN typing the code THEN the user is back in',
      (tester) async {
    await pump(
      tester,
      CommunityPage(
        store: server.store,
        playsStore: server.playsStore,
        mediaStore: server.mediaStore,
      ),
    );
    await tester.tap(find.text(AppText.communityHaveAccount));
    await settle(tester);
    await tester.enterText(find.byType(TextField).first, 'a@b.c');
    await tester.tap(find.text(AppText.communityForgotPassword));
    await settle(tester);
    await tester.tap(find.text(AppText.passwordResetSend));
    await settle(tester);
    expect(server.requests.last.path, '/auth/v1/recover');
    expect(server.requests.last.body, {'email': 'a@b.c'});
    await tester.enterText(find.widgetWithText(TextField, AppText.passwordResetCode), '123456');
    await tester.enterText(
      find.widgetWithText(TextField, AppText.communityNewPassword),
      'new password',
    );
    await tester.tap(find.text(AppText.passwordResetSave));
    await settle(tester);
    final verification =
        server.requests.firstWhere((request) => request.path == '/auth/v1/verify');
    expect(verification.body, {'type': 'recovery', 'email': 'a@b.c', 'token': '123456'});
    expect(
      server.requests.firstWhere((request) => request.path == '/auth/v1/user').body,
      {'password': 'new password'},
    );
    expect(find.text('TNDice'), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  ProfilePage profile() => ProfilePage(
        store: server.store,
        playsStore: server.playsStore,
        extrasStore: server.data.extrasStore,
        statisticsViewModel: server.data.viewModel,
      );

  Finder plus(String title) => find.byTooltip('$title +');

  GameTableFormPage form([String? gameName]) => GameTableFormPage(
        store: server.store,
        arguments: GameTableFormArguments(
          communityId: FakeCommunityServer.communityId,
          game: gameName == null
              ? null
              : server.store
                  .details(FakeCommunityServer.communityId)!
                  .games
                  .firstWhere((game) => game.name == gameName),
        ),
      );

  testWidgets('GIVEN a game WHEN adding seats THEN it stops at its number of players',
      (tester) async {
    await signIn(tester);
    await pump(tester, form('Duel'));
    expect(tester.widget<IconButton>(_button(plus(AppText.tableSeats))).onPressed, isNull);
    expect(find.text(AppText.tableMaxPlayers), findsNothing);

    // Somebody owns an expansion for six
    await tester.enterText(find.byType(TextField).first, 'brass');
    await settle(tester);
    expect(find.textContaining('6 at most, with Brass: More (casey)'), findsOneWidget);
  });

  testWidgets('GIVEN an unknown game WHEN setting its players THEN the seats follow',
      (tester) async {
    await signIn(tester);
    await pump(tester, form());
    await tester.enterText(find.byType(TextField).first, 'Homemade');
    await settle(tester);
    expect(tester.widget<IconButton>(_button(plus(AppText.tableSeats))).onPressed, isNull);
    await tester.tap(plus(AppText.tableMaxPlayers));
    await settle(tester);
    await tester.tap(plus(AppText.tableSeats));
    await settle(tester);
    await tester.tap(find.text(AppText.communitySave));
    await settle(tester);
    expect(server.parametersOf('save_table')!['p_seats'], 5);
    expect(tester.takeException(), isNull);
  });

  testWidgets('GIVEN photos WHEN filtering and opening them THEN the right ones are shown',
      (tester) async {
    await signIn(tester);
    await pump(tester, details());
    await openTab(tester, AppText.communityPhotos);
    await settle(tester);
    expect(find.text('Photos: 5'), findsOneWidget);
    expect(find.textContaining('124 of 950 MB'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'azul casey');
    await settle(tester);
    expect(find.text('Photos: 1'), findsOneWidget);
    await tester.tap(find.byType(CommunityPhotoView));
    await settle(tester);
    expect(find.text('Evening 3'), findsOneWidget);
    expect(find.text('alex, casey'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('GIVEN guides WHEN adding one THEN the title comes from YouTube', (tester) async {
    await signIn(tester);
    await pump(tester, details());
    await openTab(tester, AppText.communityGuides);
    await settle(tester);
    expect(find.text('Guides: 2'), findsOneWidget);
    await tester.tap(find.text(AppText.guidesAdd));
    await settle(tester);
    await tester.enterText(find.byType(TextField).at(0), 'youtu.be/dQw4w9WgXcQ');
    await tester.enterText(find.byType(TextField).at(2), 'Azul');
    await settle(tester);
    await tester.tap(find.text(AppText.communitySave));
    await settle(tester);
    expect(server.parametersOf('add_guide'), {
      'p_community': FakeCommunityServer.communityId,
      'p_game_id': '2',
      'p_game_name': 'Azul',
      'p_url': 'https://youtu.be/dQw4w9WgXcQ',
      'p_title': 'How to play',
      'p_language': '',
    });
    expect(tester.takeException(), isNull);
  });

  testWidgets('GIVEN a member WHEN linking them to a player THEN the plays are shared',
      (tester) async {
    await signIn(tester);
    await tester.runAsync(
      () => server.data.extrasStore.setMyPlayerId(PlayerStatisticsTestData.alex.id),
    );
    await pump(tester, details());
    await openTab(tester, AppText.communityMembers);
    await settle(tester);
    await tester.tap(find.text('Is it Casey?'));
    await settle(tester);
    await tester.tap(find.text(AppText.tableYes));
    await settle(tester);
    final plays = server.parametersOf('share_plays')!['p_plays'] as List<dynamic>;
    expect(plays, hasLength(18));
    expect(plays.toString(), contains('Longfellow'));

    await tester.tap(find.text('blake').first);
    await settle(tester);
    await tester.tap(find.text(AppText.memberStats).last);
    await settle(tester);
    expect(find.byType(MemberStatisticsPage), findsOneWidget);
    expect(find.text(AppText.playerStatsOverallSectionTitle), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('GIVEN shared plays WHEN filtering by champion THEN the crowned games are left',
      (tester) async {
    await signIn(tester);
    await pump(tester, details());
    // Alex wins 3 out of 4 plays of both games
    expect(find.byType(CrownedAvatar), findsNWidgets(2));
    expect(find.text('alex 75%'), findsNWidgets(2));
    await openFilters(tester);
    await tester.tap(find.text(AppText.championAnyone));
    await settle(tester);
    await tester.tap(find.text(AppText.championNobody));
    await settle(tester);
    expect(find.text('Games: 1'), findsOneWidget);
    expect(find.byType(CrownedAvatar), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('GIVEN no player WHEN opening the profile THEN it asks who the user is',
      (tester) async {
    await pump(tester, profile());
    expect(find.text(AppText.profileSignIn), findsOneWidget);
    await tester.tap(find.text(AppText.profilePickPlayer));
    await settle(tester);
    await tester.tap(find.text('Alex'));
    await settle(tester);
    expect(server.data.extrasStore.myPlayerId, PlayerStatisticsTestData.alex.id);
    expect(find.text(AppText.profileEdit), findsOneWidget);
    await tester.tap(find.widgetWithText(Tab, AppText.playerTabStats));
    await settle(tester);
    expect(find.text(AppText.playerStatsOverallSectionTitle), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('GIVEN an account WHEN opening the profile THEN tables and crowns are shown',
      (tester) async {
    await signIn(tester);
    await pump(tester, profile());
    expect(find.text(AppText.communityMyTables), findsOneWidget);
    expect(find.byType(CrownsCard), findsOneWidget);
    expect(find.byType(CrownIcon), findsNWidgets(2));
    await tester.tap(find.widgetWithText(GamesLayoutMenu, AppText.gamesLayoutPhotos));
    await settle(tester);
    await tester.tap(find.text(AppText.gamesLayoutList).last);
    await settle(tester);
    expect(find.byType(CrownIcon), findsNWidgets(2));

    // The history has the lost play too, and only the one game
    final crowns = find.byType(CrownsCard);
    final crown = tester.widget<CrownsCard>(crowns).crowns.first;
    await tester.tap(find.descendant(of: crowns, matching: find.text(crown.gameName)));
    await settle(tester);
    expect(pushedRoutes.last.name, PlayerPlaysPage.pageRoute);
    final arguments = pushedRoutes.last.arguments! as PlayerPlaysPageArguments;
    final plays = arguments.source!.plays(arguments.player, arguments.filter);
    expect(plays, hasLength(crown.record.plays));
    expect(plays.map((play) => play.boardGame!.name).toSet(), {crown.gameName});
    tester.state<NavigatorState>(find.byType(Navigator)).pop();
    await settle(tester);
    await tester.tap(find.text(AppText.profileAccount));
    await settle(tester);
    expect(pushedRoutes.last.name, CommunityPage.pageRoute);
    expect(tester.takeException(), isNull);
  });

  testWidgets('GIVEN the profile WHEN changing the name THEN it changes everywhere',
      (tester) async {
    registerFallbackValue(PlayerStatisticsTestData.alex);
    final playersStore = server.data.playersStore;
    when(() => playersStore.createOrUpdatePlayer(any()))
        .thenAnswer((_) async => Result<Player?>.success());
    await signIn(tester);
    await tester.runAsync(
      () => server.data.extrasStore.setMyPlayerId(PlayerStatisticsTestData.alex.id),
    );
    await pump(tester, profile());
    await tester.tap(find.byIcon(AppIcons.edit));
    await settle(tester);
    expect(find.textContaining('@alex'), findsWidgets);
    await tester.enterText(find.byType(TextField), 'Alex the Great');
    await tester.tap(find.text(AppText.ok));
    await settle(tester);
    expect(server.parametersOf('set_display_name'), {'p_name': 'Alex the Great'});
    expect(find.text('Alex the Great'), findsOneWidget);
    final player =
        verify(() => playersStore.createOrUpdatePlayer(captureAny())).captured.single as Player;
    expect(player.id, PlayerStatisticsTestData.alex.id);
    expect(player.name, 'Alex the Great');
    expect(tester.takeException(), isNull);
  });

  testWidgets('GIVEN no internet WHEN opening the profile THEN it still works', (tester) async {
    await signIn(tester);
    server.answers['/rest/v1/friendships'] = Response('{}', 500);
    await pump(tester, profile());
    expect(find.byType(SnackBar), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('GIVEN shared games WHEN they are games of friends THEN owners are only proposed',
      (tester) async {
    await signIn(tester);
    await tester.runAsync(() => server.store.loadCommunity(FakeCommunityServer.communityId));
    const brass = BoardGameDetails(id: 'x', name: 'brass', isFriends: true);
    const azul = BoardGameDetails(id: 'y', name: 'Azul', isFriends: true);
    const duel = BoardGameDetails(id: 'z', name: 'Duel', isFriends: true);
    const games = [brass, azul, duel];
    final extrasStore = server.data.extrasStore;
    final ownersStore = GameOwnersStore(extrasStore, server.data.playersStore, server.store);
    await pump(tester, OwnerProposalsPage(ownersStore: ownersStore, boardGames: games));
    // Not my own one
    expect(find.text('Maybe blake?'), findsNWidgets(2));
    expect(find.text('Maybe casey?'), findsOneWidget);
    expect(games.expand((game) => ownersStore.ownersOf(game)), isEmpty);

    Future<void> tap(Finder finder) async {
      await tester.runAsync(() async {
        await tester.tap(finder);
        await Future<void>.delayed(const Duration(milliseconds: 100));
      });
      await settle(tester);
    }

    await tap(find.byTooltip('No, blake does not have Azul'));
    expect(find.text('Maybe blake?'), findsOneWidget);
    await tap(find.text(AppText.ownersAcceptAll));
    expect(find.text(AppText.ownersProposalsNone), findsOneWidget);
    expect(ownersStore.ownersOf(azul), isEmpty);
    expect(ownersStore.ownersOf(brass).single.name, 'blake');

    // The name is still known without the community, and follows the player once linked
    await tester.runAsync(() => server.store.signOut());
    expect(ownersStore.ownersOf(brass).single.name, 'blake');
    await tester.runAsync(
      () => extrasStore.setCommunityPlayer(
        FakeCommunityServer.blakeId,
        PlayerStatisticsTestData.blake.id,
      ),
    );
    expect(ownersStore.ownersOf(brass).single.id, PlayerStatisticsTestData.blake.id);
    expect(tester.takeException(), isNull);
  });

  testWidgets('GIVEN a friend WHEN tapping on them THEN they can be invited without a code',
      (tester) async {
    await signIn(tester);
    await pump(
      tester,
      CommunityPage(
        store: server.store,
        playsStore: server.playsStore,
        mediaStore: server.mediaStore,
      ),
    );
    await tester.tap(find.textContaining(AppText.communityTabFriends));
    await settle(tester);
    await tester.tap(find.text('blake'));
    await settle(tester);
    await tester.tap(find.text('Invite to TNDice'));
    await settle(tester);
    expect(server.parametersOf('invite_to_community'), {
      'p_community': FakeCommunityServer.communityId,
      'p_username': 'blake',
    });
    expect(tester.takeException(), isNull);
  });

  testWidgets('GIVEN a friend with another name WHEN opening the friends THEN both names are there',
      (tester) async {
    server
      ..blakeName = 'NYX'
      ..pictureId = 'picture';
    await signIn(tester);
    await pump(
      tester,
      CommunityPage(
        store: server.store,
        playsStore: server.playsStore,
        mediaStore: server.mediaStore,
      ),
    );
    expect(find.text('3 members, ${AppText.communityOwner}'), findsOneWidget);
    // The logo and the face of Blake
    expect(find.byType(Image), findsAtLeast(2));
    await tester.tap(find.textContaining(AppText.communityTabFriends));
    await settle(tester);
    expect(find.text('NYX'), findsOneWidget);
    expect(find.text('@blake'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('GIVEN somebody new WHEN opening the community THEN it says what is missing',
      (tester) async {
    final playersStore = server.data.playersStore;
    registerFallbackValue(PlayerStatisticsTestData.alex);
    when(() => playersStore.activePlayers).thenReturn(const []);
    when(() => playersStore.playersById).thenReturn(const {});
    when(() => playersStore.createOrUpdatePlayer(any())).thenAnswer((invocation) async {
      final player = invocation.positionalArguments.single as Player;
      when(() => playersStore.playersById).thenReturn({player.id: player});
      when(() => playersStore.activePlayers).thenReturn([player]);
      return Result.success(data: player);
    });
    await signIn(tester);
    await pump(tester, details());
    expect(find.text(AppText.setupTitleMe), findsOneWidget);
    await tester.tap(find.text(AppText.setupMe));
    await settle(tester);
    expect(find.text(AppText.setupPick), findsNothing);
    await tester.tap(find.text('Add me as alex'));
    await settle(tester);
    expect(server.data.extrasStore.myPlayerId, isNotNull);
    expect(find.text(AppText.setupTitleMe), findsNothing);

    // The others are optional
    expect(find.text(AppText.setupTitleOthers), findsOneWidget);
    await tester.tap(find.text('Link the members you play with (2)'));
    await settle(tester);
    expect(find.textContaining(AppText.memberNotLinked), findsNWidgets(2));
    await openTab(tester, AppText.communityGames);
    await settle(tester);
    await tester.tap(find.text(AppText.setupHide));
    await settle(tester);
    expect(find.text(AppText.setupTitleOthers), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('GIVEN a new member WHEN joining THEN they decide what to share', (tester) async {
    await tester.runAsync(
      () => server.data.extrasStore.setMyPlayerId(PlayerStatisticsTestData.alex.id),
    );
    await signIn(tester);
    await pump(
      tester,
      CommunityPage(
        store: server.store,
        playsStore: server.playsStore,
        mediaStore: server.mediaStore,
      ),
    );
    server.asksAboutPlays = true;
    await tester.tap(find.text(AppText.communityAccept).first);
    await settle(tester);
    expect(find.text('What can TNDice see of your plays?'), findsOneWidget);
    await tester.tap(find.text(AppText.sharingAll));
    await settle(tester);
    expect(server.parametersOf('set_shares_all_plays'), {
      'p_community': FakeCommunityServer.communityId,
      'p_shares': true,
    });
    expect(server.store.communities.single.sharesAllPlays, isTrue);
    // Everything of the user is sent now
    final plays = server.parametersOf('share_plays')!['p_plays'] as List<dynamic>;
    expect(plays, isNotEmpty);
    expect(tester.takeException(), isNull);
  });

  testWidgets('GIVEN plays WHEN opening the crowns THEN every game has a king or somebody close',
      (tester) async {
    await signIn(tester);
    await pump(tester, details());
    await openTab(tester, AppText.championCrowns);
    await settle(tester);
    expect(find.textContaining(AppText.crownsLeaderboard), findsOneWidget);
    expect(find.textContaining('Games: 2, crowns: 2'), findsOneWidget);
    await openFilters(tester);
    await tester.tap(find.text(AppText.crownsAll));
    await settle(tester);
    await tester.tap(find.text(AppText.crownsToTake).last);
    await settle(tester);
    expect(find.textContaining('Games: 0, crowns: 0'), findsOneWidget);
    await tester.tap(find.text(AppText.crownsToTake));
    await settle(tester);
    await tester.tap(find.text(AppText.crownsMine).last);
    await settle(tester);
    await tester.tap(find.text('Brass').last);
    await settle(tester);
    expect(pushedRoutes.last.name, PlayerPlaysPage.pageRoute);
    expect(tester.takeException(), isNull);
  });

  testWidgets('GIVEN plays that only others have recorded WHEN adding them THEN they are mine too',
      (tester) async {
    server
      ..recorderId = FakeCommunityServer.blakeId
      ..note = 'Close game';
    final data = server.data;
    final playersById = <String, Player>{};
    final playthroughs = <Playthrough>[];
    final games = ObservableMap.of(
      {for (final game in data.boardGamesStore.allBoardGames) game.id: game},
    );
    registerFallbackValue(PlayerStatisticsTestData.alex);
    registerFallbackValue(games.values.first);
    registerFallbackValue(DateTime(2020));
    when(() => data.playersStore.playersById).thenReturn(playersById);
    when(() => data.playersStore.activePlayers).thenAnswer((_) => playersById.values.toList());
    when(() => data.playersStore.createOrUpdatePlayer(any())).thenAnswer((invocation) async {
      final player = invocation.positionalArguments.single as Player;
      playersById[player.id] = player;
      return Result.success(data: player);
    });
    when(() => data.boardGamesStore.allBoardGamesMap).thenReturn(games);
    when(() => data.boardGamesStore.addOrUpdateBoardGame(any())).thenAnswer((invocation) async {
      final game = invocation.positionalArguments.single as BoardGameDetails;
      games[game.id] = game;
    });
    when(() => data.playthroughsStore.createPlaythrough(any(), any(), any(), any(), any(),
            notes: any(named: 'notes')))
        .thenAnswer((invocation) async {
      final playthrough = Playthrough(
        id: 'copy${playthroughs.length}',
        boardGameId: invocation.positionalArguments.first as String,
        playerIds: (invocation.positionalArguments[1] as List<Player>)
            .map((player) => player.id)
            .toList(),
        scoreIds: const [],
        startDate: invocation.positionalArguments[3] as DateTime,
        endDate: (invocation.positionalArguments[3] as DateTime)
            .add(invocation.positionalArguments[4] as Duration),
        status: PlaythroughStatus.Finished,
        notes: invocation.namedArguments[#notes] as List<PlaythroughNote>?,
      );
      playthroughs.add(playthrough);
      return playthrough;
    });
    await signIn(tester);
    await pump(tester, details());
    expect(find.text(AppText.historyImportTitle), findsOneWidget);
    expect(server.playsStore.playsToImport, hasLength(8));

    await tester.tap(find.text(AppText.historyImportButton));
    await settle(tester);
    expect(find.textContaining('New players on this phone: Karim, alex, blake.'), findsOneWidget);
    await tester.tap(find.text(AppText.tableYes));
    await settle(tester);

    expect(playthroughs, hasLength(8));
    // Me, the other member and somebody without an account
    expect(playersById.values.map((player) => player.name).toSet(), {'alex', 'blake', 'Karim'});
    expect(playthroughs.first.notes!.single.text, 'Close game');
    expect(data.extrasStore.expansionIds['copy0'], ['more']);
    expect(games['more']!.isExpansion, isTrue);
    expect(data.extrasStore.myPlayerId, isNotNull);
    expect(data.extrasStore.importedPlays, hasLength(8));
    expect(games.values.where((game) => game.name == 'Azul'), hasLength(1));
    expect(playthroughs.first.playerIds.first, data.extrasStore.myPlayerId);
    expect(
      playersById[data.extrasStore.firstPlayerIds['copy0']]!.name,
      'blake',
    );
    expect(server.playsStore.playsToImport, isEmpty);
    expect(find.text(AppText.historyImportTitle), findsNothing);

    // The recorder corrects the points and the note, and I have added a note of my own
    final scores = <Score>[];
    final corrected = <String>[];
    registerFallbackValue(playthroughs.first);
    registerFallbackValue(const Score(id: '', playerId: '', boardGameId: ''));
    playthroughs[0] = playthroughs.first.copyWith(notes: [
      ...playthroughs.first.notes!,
      PlaythroughNote(id: 'mine', text: 'My first win', createdAt: DateTime(2026)),
    ]);
    when(() => data.playthroughsStore.finishedPlaythroughs).thenReturn(playthroughs);
    when(() => data.playthroughsStore.updatePlaythrough(any())).thenAnswer((invocation) async {
      final playthrough = invocation.positionalArguments.single as Playthrough;
      playthroughs[playthroughs.indexWhere((other) => other.id == playthrough.id)] = playthrough;
      return true;
    });
    when(() => data.scoresStore.addOrUpdateScore(any())).thenAnswer((invocation) async {
      scores.add(invocation.positionalArguments.single as Score);
      return true;
    });
    server
      ..points = 99
      ..note = 'Very close game'
      ..playsStore.onCorrected.add((play) => corrected.add(play.playId));
    await tester.runAsync(() => server.playsStore.load(FakeCommunityServer.communityId));
    expect(corrected, ['play0']);
    expect(scores.first.score, 99);
    expect(scores.first.playerId, data.extrasStore.myPlayerId);
    expect(
      playthroughs.first.notes!.map((note) => note.text),
      ['Very close game', 'My first win'],
    );
    expect(playthroughs.first.playerIds.toSet(), playersById.keys.toSet());

    // Only once
    await tester.runAsync(() => server.playsStore.load(FakeCommunityServer.communityId));
    expect(corrected, hasLength(1));
    expect(tester.takeException(), isNull);
  });

  testWidgets('GIVEN shared plays WHEN tapping one THEN its details open', (tester) async {
    await signIn(tester);
    await tester.runAsync(() => server.playsStore.load(FakeCommunityServer.communityId));
    final viewModel = PlayerStatisticsViewModel.shared(
      ConvertedSharedPlays(server.playsStore.of(FakeCommunityServer.communityId)!.plays),
    );
    final alex = viewModel.player(FakeCommunityServer.alexId)!;
    final page = PlayerPlaysPage(viewModel: viewModel, player: alex);
    getIt
      ..registerSingleton<CommunityStore>(server.store)
      ..registerSingleton<PlaythroughsStore>(server.data.playthroughsStore)
      ..registerSingleton<BoardGamesStore>(server.data.boardGamesStore);
    addTearDown(() async {
      await getIt.unregister<CommunityStore>();
      await getIt.unregister<PlaythroughsStore>();
      await getIt.unregister<BoardGamesStore>();
    });

    // Not on this phone
    when(() => server.data.playthroughsStore.finishedPlaythroughs).thenReturn(const []);
    await pump(tester, page);
    expect(
      find.descendant(of: find.byType(AppBar), matching: find.byType(CommunityUserAvatar)),
      findsOneWidget,
    );
    // The same filters as for the plays on this phone
    await tester.tap(find.text(AppText.playSearchFilters));
    await settle(tester);
    expect(find.text(AppText.playSearchWinner), findsOneWidget);
    expect(find.text(AppText.playSearchAddPlayer), findsOneWidget);
    expect(find.text(AppText.playSearchWithNotes), findsOneWidget);
    await tester.tap(find.text(AppText.playSearchFilters));
    await settle(tester);
    await tester.tap(find.text('Azul').first);
    await settle(tester);
    expect(find.byType(PlayDetailsPage), findsOneWidget);
    expect(find.text('12'), findsOneWidget);
    expect(find.text(AppText.playDetailsOtherPlayer), findsOneWidget);
    expect(find.text(AppText.playDetailsWentFirst), findsOneWidget);
    expect(find.text('1 h 30 min'), findsOneWidget);
    tester.state<NavigatorState>(find.byType(Navigator)).pop();
    await settle(tester);

    // On this phone it can be changed
    final boardGame = server.data.boardGamesStore.allBoardGames.first;
    final play = viewModel.plays(alex, const PlayStatsFilter()).first.playthrough;
    when(() => server.data.playthroughsStore.finishedPlaythroughs).thenReturn([
      play.copyWith(id: 'play0', boardGameId: boardGame.id),
    ]);
    await tester.tap(find.text('Brass').first);
    await settle(tester);
    expect(pushedRoutes.last.name, EditPlaythroughPage.pageRoute);
    final arguments = pushedRoutes.last.arguments! as EditPlaythroughPageArguments;
    expect(arguments.playthroughId, 'play0');
    expect(arguments.boardGameId, boardGame.id);
    expect(tester.takeException(), isNull);
  });

  testWidgets('GIVEN a game of the community WHEN comparing THEN everybody has a row',
      (tester) async {
    await signIn(tester);
    await tester.runAsync(() => server.playsStore.load(FakeCommunityServer.communityId));
    await pump(
      tester,
      GameStatisticsPage(
        store: server.store,
        playsStore: server.playsStore,
        viewModel: server.data.viewModel,
        communityId: FakeCommunityServer.communityId,
        gameName: 'Brass',
      ),
    );
    // Not on this phone, so these are the shared ones
    expect(find.text(AppText.playerStatsOverallSectionTitle), findsOneWidget);
    await tester.tap(find.text(AppText.gameCompare));
    await settle(tester);
    expect(find.text('alex (you)'), findsOneWidget);
    expect(find.text('blake'), findsOneWidget);
    expect(find.byType(CrownedAvatar), findsOneWidget);
    expect(find.textContaining('You are number 1 of 2'), findsOneWidget);
    await tester.tap(find.text(AppText.gameCompareSortWinRate));
    await settle(tester);
    await tester.tap(find.text(AppText.gameCompareSortBest).last);
    await settle(tester);
    expect(tester.takeException(), isNull);
  });

  testWidgets('GIVEN shared plays WHEN opening the stats THEN every card is there', (tester) async {
    await signIn(tester);
    await pump(tester, details());
    await openTab(tester, AppText.communityStats);
    await settle(tester);
    for (final title in [
      AppText.playerStatsOverallSectionTitle,
      AppText.communityStatsRanking,
      AppText.communityStatsMostPlayed,
      AppText.communityStatsRivalries,
      AppText.communityStatsActivity,
      AppText.communityStatsRecords,
    ]) {
      expect(find.text(title), findsOneWidget, reason: title);
    }
    expect(find.text('alex vs blake'), findsNWidgets(2));
    // Alex wins the 6 older plays, then Blake the last 2
    expect(find.text('6 - 2'), findsNWidgets(2));
    expect(find.text('6 wins'), findsOneWidget);

    await openFilters(tester);
    await tester.tap(find.text(AppText.playStatsFilterTypeAll));
    await settle(tester);
    await tester.tap(find.text(AppText.playStatsFilterTypeCoop).last);
    await settle(tester);
    expect(find.text(AppText.playStatsNoResults), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('GIVEN an open page WHEN coming back to the app THEN the new scores are there',
      (tester) async {
    final maxAge = CommunityPlaysStore.maxAge;
    CommunityPlaysStore.maxAge = Duration.zero;
    addTearDown(() => CommunityPlaysStore.maxAge = maxAge);
    await signIn(tester);
    await pump(tester, details());
    await openTab(tester, AppText.communityStats);
    await settle(tester);
    expect(find.text('Zoo'), findsNothing);

    // Somebody else has played in the meantime
    server.hasManyGames = true;
    for (final state in [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(state);
    }
    await settle(tester);

    List<String?> scoredGames() => tester
        .widgetList<PlayerStatisticsRow>(find.byType(PlayerStatisticsRow))
        .where((row) => row.subtitle == 'alex' || row.subtitle == 'blake')
        .map((row) => row.title)
        .toList();
    expect(scoredGames(), ['azul', 'Brass', 'Catan', 'Duel', 'Éclair']);
    final search = find.widgetWithText(BgcSearchField, AppText.communityStatsSearchScores);
    await tester.ensureVisible(search);
    await tester.pump(const Duration(milliseconds: 500));
    await tester.enterText(
      find.descendant(of: search, matching: find.byType(TextField)),
      'blake',
    );
    await settle(tester);
    expect(scoredGames(), ['Éclair', 'Zoo']);
    expect(tester.takeException(), isNull);
  });

  testWidgets('GIVEN plays of last year WHEN choosing it THEN its crowns are there',
      (tester) async {
    server.hasLastYear = true;
    final year = DateTime.now().year;
    await signIn(tester);
    await pump(tester, details());
    await openTab(tester, AppText.championCrowns);
    await settle(tester);
    expect(find.text('${AppText.crownsLeaderboard} $year'), findsOneWidget);
    // Root was only played last year
    expect(find.textContaining('Games: 3, crowns: 2'), findsOneWidget);
    expect(find.textContaining('Not played yet in $year'), findsOneWidget);
    expect(find.textContaining('Champion of ${year - 1}: blake'), findsNWidgets(2));
    await openFilters(tester);
    await tester.tap(find.text('$year'));
    await settle(tester);
    await tester.tap(find.text('${year - 1}').last);
    await settle(tester);
    expect(find.text('${AppText.crownsLeaderboard} ${year - 1}'), findsOneWidget);
    expect(find.textContaining('Games: 2, crowns: 2'), findsOneWidget);

    await tester.tap(find.text('${year - 1}'));
    await settle(tester);
    await tester.tap(find.text(AppText.playStatsFilterPeriodAllTime).last);
    await settle(tester);
    expect(
      find.text('${AppText.crownsLeaderboard} ${AppText.crownsAllTime}'),
      findsOneWidget,
    );
    expect(find.textContaining('Games: 3, crowns:'), findsOneWidget);
    expect(find.textContaining('Champion of'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('GIVEN my community WHEN tapping its logo THEN it can be changed', (tester) async {
    await signIn(tester);
    await pump(tester, details());
    await tester.tap(
      find.descendant(of: find.byType(CommunityHeader), matching: find.byType(CommunityPicture)),
    );
    await settle(tester);
    expect(find.text(AppText.communityAddLogo), findsOneWidget);
    expect(find.text(AppText.communityRename), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('GIVEN the games WHEN opening the crowns THEN all kings are there', (tester) async {
    await signIn(tester);
    await pump(
      tester,
      Scaffold(
        body: createCollectionsPage(
          ExpansionsTestData(),
          crowns: AllCrowns(store: server.store, playsStore: server.playsStore),
        ),
      ),
    );
    await tester.tap(find.text(AppText.championCrowns));
    await settle(tester);
    expect(find.textContaining(AppText.crownsLeaderboard), findsOneWidget);
    expect(find.textContaining('Games: 2, crowns: 2'), findsOneWidget);
    await tester.tap(find.text(AppText.wishlistCollectionToggleButtonText));
    await settle(tester);
    expect(find.textContaining(AppText.crownsLeaderboard), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('GIVEN tables WHEN opening them THEN it says who can bring the game', (tester) async {
    server.blakeName = 'NYX';
    await signIn(tester);
    await pump(tester, tablePage('open'));
    expect(find.text('Can bring it: casey'), findsOneWidget);

    await pump(tester, const SizedBox());
    await pump(tester, tablePage('mine'));
    expect(find.text('Can bring it: You'), findsOneWidget);
    expect(find.text('Also has it: NYX'), findsOneWidget);
    expect(find.textContaining('Who has it: casey'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('GIVEN a friend WHEN opening their games THEN the common ones can be filtered',
      (tester) async {
    server.blakeName = 'NYX';
    await signIn(tester);
    final boardGame = server.data.boardGamesStore.allBoardGames
        .firstWhere((game) => game.name == 'Unplayed');
    final nyx = server.ownersStore.ofUser(server.store.user(FakeCommunityServer.blakeId)!);
    await tester.runAsync(() => server.ownersStore.setOwners(boardGame, [nyx]));
    getIt
      ..registerSingleton<GameOwnersStore>(server.ownersStore)
      ..registerSingleton<BoardGamesStore>(server.data.boardGamesStore);
    addTearDown(() async {
      await getIt.unregister<GameOwnersStore>();
      await getIt.unregister<BoardGamesStore>();
    });
    await pump(
      tester,
      MemberStatisticsPage(
        playsStore: server.playsStore,
        user: server.store.user(FakeCommunityServer.blakeId)!,
        opensCollection: true,
      ),
    );
    expect(find.text('NYX'), findsOneWidget);
    expect(server.ownersStore
        .gamesOf(nyx, server.data.boardGamesStore.allBoardGames)
        .map((game) => (game.name, game.isMine)), [
      ('Azul', false),
      ('Brass', false),
      ('Unplayed', true),
    ]);
    expect(find.textContaining('Games: 3, you both have: 1'), findsOneWidget);
    await openFilters(tester);
    await tester.tap(find.text(AppText.collectionAll));
    await settle(tester);
    await tester.tap(find.text(AppText.collectionCommon).last);
    await settle(tester);
    expect(find.textContaining('Games: 1, you both have: 1'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('GIVEN a game WHEN tapping its owners THEN they can be changed', (tester) async {
    await signIn(tester);
    final boardGamesStore = server.data.boardGamesStore;
    final boardGame = boardGamesStore.allBoardGames.firstWhere((game) => game.name == 'Unplayed');
    when(() => boardGamesStore.allBoardGamesMap)
        .thenReturn(ObservableMap.of({boardGame.id: boardGame}));
    await pump(
      tester,
      Scaffold(
        body: GameOwnersRow(
          ownersStore: server.ownersStore,
          boardGamesStore: boardGamesStore,
          boardGameId: boardGame.id,
        ),
      ),
    );
    expect(find.text('Owner: You'), findsOneWidget);
    await tester.tap(find.text('Owner: You'));
    await settle(tester);
    await tester.tap(find.text('casey'));
    await tester.tap(find.text(AppText.ok));
    await settle(tester);
    expect(find.text('Owner: You, casey'), findsOneWidget);
    expect(find.text(AppText.ownersTapToChange), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('GIVEN tables WHEN looking at them THEN every seat has a chair', (tester) async {
    await signIn(tester);
    await pump(tester, details());
    await openTab(tester, AppText.communityTables);
    await settle(tester);
    final views = tester.widgetList<SeatsView>(find.byType(SeatsView)).toList();
    expect(views.map((view) => view.seats), unorderedEquals([4, 3, 2]));
    expect(views.map((view) => view.players.length), [1, 1, 1]);
    expect(tester.takeException(), isNull);
  });

  testWidgets('GIVEN a free chair WHEN tapping it THEN the seat is taken', (tester) async {
    await signIn(tester);
    await pump(
      tester,
      GameTablePage(
        store: server.store,
        playsStore: server.playsStore,
        mediaStore: server.mediaStore,
        boardGamesStore: server.data.boardGamesStore,
        playersStore: server.data.playersStore,
        tableId: 'open',
      ),
    );
    final seats = tester.getRect(find.byType(SeatsView));
    // The host sits at the top, the other chair is at the bottom
    await tester.tapAt(seats.topCenter + const Offset(0, 20));
    await settle(tester);
    expect(server.parametersOf('join_table'), isNull);
    await tester.tapAt(seats.bottomCenter - const Offset(0, 40));
    await settle(tester);
    expect(server.parametersOf('join_table'), {'p_table': 'open'});
    expect(tester.takeException(), isNull);
  });

  testWidgets('GIVEN many seats WHEN drawing them THEN no chairs overlap', (tester) async {
    for (final seats in [1, 2, 5, 12, 30]) {
      await pump(
        tester,
        Center(
          child: SeatsView(
            size: const Size(116, 96),
            seats: seats,
            players: const [],
            gameId: '',
            imageUrl: null,
          ),
        ),
      );
      final chairs = find.descendant(
        of: find.byType(SeatsView),
        matching: find.byType(TweenAnimationBuilder<double>),
      );
      expect(chairs, findsNWidgets(seats));
      final centers = [for (var i = 0; i < seats; i++) tester.getCenter(chairs.at(i))];
      final width = tester.getSize(chairs.first).width;
      for (var i = 1; i < seats; i++) {
        expect((centers[i] - centers[i - 1]).distance, greaterThan(width * 0.95));
      }
    }
  });

  testWidgets('GIVEN a community WHEN making it the home page THEN it is remembered',
      (tester) async {
    addTearDown(() => homeCommunityId.value = null);
    await signIn(tester);
    await pump(tester, details());
    await tester.tap(find.byTooltip(AppText.homeCommunityOption));
    await settle(tester);
    expect(homeCommunityId.value, FakeCommunityServer.communityId);

    homeCommunityId.value = null;
    await pump(tester, Material(child: CommunitySuggestion(store: server.store)));
    await tester.tap(find.text('Show TNDice here'));
    expect(homeCommunityId.value, FakeCommunityServer.communityId);
  });

  testWidgets('GIVEN a game of somebody else WHEN logging a play THEN it can be picked',
      (tester) async {
    final data = server.data;
    final games = ObservableMap.of(
      {for (final game in data.boardGamesStore.allBoardGames) game.id: game},
    );
    registerFallbackValue(games.values.first);
    when(() => data.boardGamesStore.allBoardGamesMap).thenReturn(games);
    when(() => data.playthroughsStore.playthroughs).thenReturn(ObservableList.of(const []));
    when(() => data.boardGamesStore.addOrUpdateBoardGame(any())).thenAnswer((invocation) async {
      final game = invocation.positionalArguments.single as BoardGameDetails;
      games[game.id] = game;
    });
    // The community hasn't been opened yet
    await tester.runAsync(() => server.store.signIn('a@b.c', 'password'));
    BoardGameDetails? picked;
    await pump(
      tester,
      Builder(
        builder: (context) => TextButton(
          onPressed: () async => picked = await Navigator.push<BoardGameDetails>(
            context,
            MaterialPageRoute<BoardGameDetails>(
              builder: (_) => PickGamePage(
                boardGamesStore: data.boardGamesStore,
                playthroughsStore: data.playthroughsStore,
                communityStore: server.store,
                communityPlaysStore: server.playsStore,
              ),
            ),
          ),
          child: const Text('open'),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await settle(tester);
    expect(find.text('Duel'), findsNothing);
    await tester.tap(find.text(AppText.logGameFilterCommunity));
    await settle(tester);
    expect(find.text('Brass'), findsOneWidget);
    expect(find.text('Brass: More'), findsNothing);
    await tester.tap(find.text('Duel'));
    await settle(tester);
    expect(picked!.name, 'Duel');
    expect(picked!.maxPlayers, 2);
    expect(picked!.isInAnyCollection, isFalse);
    expect(games['3'], picked);
    expect(tester.takeException(), isNull);
  });

  testWidgets('GIVEN shared plays WHEN opening the history THEN all of them can be searched',
      (tester) async {
    await signIn(tester);
    await tester.runAsync(() => server.playsStore.load(FakeCommunityServer.communityId));
    await pump(tester, details());
    await openTab(tester, AppText.communityPlays);
    await settle(tester);
    expect(find.text('8 plays'), findsOneWidget);
    expect(find.text('Brass'), findsWidgets);
    expect(find.textContaining('blake'), findsWidgets);
    await tester.enterText(find.byType(TextField), 'nothing like that');
    await settle(tester);
    expect(find.text('Brass'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('GIVEN a table with strangers WHEN starting its game THEN everybody plays',
      (tester) async {
    server.isTableNow = true;
    final data = server.data;
    final playersById = <String, Player>{};
    registerFallbackValue(PlayerStatisticsTestData.alex);
    registerFallbackValue(data.boardGamesStore.allBoardGames.first);
    // Nobody is linked on this phone
    when(() => data.playersStore.playersById).thenReturn(playersById);
    when(() => data.playersStore.activePlayers).thenAnswer((_) => playersById.values.toList());
    when(() => data.playersStore.createOrUpdatePlayer(any())).thenAnswer((invocation) async {
      final player = invocation.positionalArguments.single as Player;
      playersById[player.id] = player;
      return Result.success(data: player);
    });
    when(() => data.boardGamesStore.addOrUpdateBoardGame(any())).thenAnswer((_) async {});
    await signIn(tester);
    await pump(tester, tablePage('mine'));
    await tester.ensureVisible(find.text(AppText.tablePlay));
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(find.text(AppText.tablePlay));
    await settle(tester);
    final arguments = pushedRoutes.last.arguments! as PlayNowArguments;
    expect(arguments.boardGame.name, 'Brass');
    expect(arguments.players.map((player) => player.name), ['alex', 'blake', 'casey']);
    expect(data.extrasStore.myPlayerId, arguments.players.first.id);

    // The same from the page to log a game
    const brass = BoardGameDetails(id: '1', name: 'brass');
    final table = server.playsStore.tableNow(brass)!;
    expect(table.id, 'mine');
    final players = (await tester.runAsync(() => server.playsStore.playersAt(table)))!;
    expect(players.map((player) => player.id), arguments.players.map((player) => player.id));
    expect(playersById, hasLength(3));
    expect(
      server.playsStore.tableNow(const BoardGameDetails(id: '9', name: 'Chess')),
      isNull,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('GIVEN an expansion WHEN opening the community THEN its base game shows it',
      (tester) async {
    await signIn(tester);
    await pump(tester, details());
    expect(find.text('+1'), findsOneWidget);
    expect(find.text('Brass: More'), findsNothing);
    await tester.tap(find.byWidgetPredicate(
      (widget) => widget is BoardGameTile && widget.name == 'Brass',
    ));
    await settle(tester);
    expect(find.text('Brass: More'), findsOneWidget);
    expect(find.text('Owned by casey'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}

Finder _button(Finder tooltip) =>
    find.ancestor(of: tooltip, matching: find.byType(IconButton));
