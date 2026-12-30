import 'dart:convert';

import 'package:board_games_companion/common/app_text.dart';
import 'package:board_games_companion/models/community/community_models.dart';
import 'package:board_games_companion/models/hive/board_game_details.dart';
import 'package:board_games_companion/services/bgg_token_service.dart';
import 'package:board_games_companion/services/community_client.dart';
import 'package:board_games_companion/stores/community_store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart';
import 'package:http/testing.dart';
import 'package:mobx/mobx.dart' show ObservableList;
import 'package:mocktail/mocktail.dart';

import '../mocks/fake_community_server.dart';

void main() {
  late FakeCommunityServer server;

  setUp(() => server = FakeCommunityServer());

  Matcher throwsMessage(String message) =>
      throwsA(isA<CommunityException>().having((e) => e.message, 'message', message));

  test('GIVEN an account WHEN signing in THEN everything is loaded and owned games are shared',
      () async {
    await server.store.signIn(' alex@example.com ', 'password');

    expect(server.store.me!.username, 'alex');
    expect(server.store.friends.map((friend) => friend.username), ['blake']);
    expect(server.store.communities.single.name, 'TNDice');
    expect(server.store.invites.single.invitedBy, 'blake');
    expect(server.requests.first.body['email'], 'alex@example.com');
    final games = server.parametersOf('share_games')!['p_games'] as List<dynamic>;
    expect(games, hasLength(4));
    expect((games.first as Json).keys, isNot(contains('rating')));

    final numberOfCalls =
        server.requests.where((request) => request.path.endsWith('share_games')).length;
    await server.store.refresh();
    expect(
      server.requests.where((request) => request.path.endsWith('share_games')),
      hasLength(numberOfCalls),
    );
  });

  test('GIVEN a shared token WHEN joining and leaving THEN it comes and goes', () async {
    server.sharedToken = 'from-the-owner';
    await server.store.signIn('a@b.c', 'password');
    expect(server.tokenService.hasOwnToken, isFalse);
    expect(server.tokenService.headers['authorization'], 'Bearer from-the-owner');

    // It works without internet, and next time
    server.answers['/rest/v1/community_tokens'] = Response('{}', 500);
    await server.store.refresh();
    final nextTime = BggTokenService(server.fileService);
    await nextTime.load();
    expect(nextTime.token, 'from-the-owner');

    // An own one is stronger
    await server.tokenService.save('mine');
    expect(server.tokenService.token, 'mine');
    await server.tokenService.save('');
    expect(server.tokenService.token, 'from-the-owner');

    server.answers.clear();
    server.sharedToken = null;
    await server.store.refresh();
    expect(server.tokenService.hasToken, isFalse);
    expect(server.tokenService.headers, isEmpty);
  });

  test('GIVEN a token that is shared WHEN changing it THEN the members get the new one', () async {
    await server.store.signIn('a@b.c', 'password');
    await server.tokenStore.changeToken(' first ');
    expect(server.parametersOf('share_token'), isNull);
    await server.tokenStore.setShared(FakeCommunityServer.communityId, isShared: true);
    expect(server.sharedToken, 'first');
    await server.tokenStore.changeToken('second');
    expect(server.sharedToken, 'second');
    await server.tokenStore.changeToken('');
    expect(server.sharedToken, isNull);
    expect(server.tokenService.hasToken, isFalse);
  });

  test('GIVEN photos WHEN grouping games THEN the shared ones come before those of the user', () {
    const members = [CommunityUser(id: 'a', username: 'alex')];
    Json row(String id, String? imageUrl) => {
          'user_id': 'a',
          'game_id': id,
          'name': 'Game $id',
          'is_expansion': false,
          // The key is missing until the server is updated
          if (imageUrl != null) 'image_url': imageUrl,
        };
    final games = groupCommunityGames(
      [row('1', 'shared'), row('2', null), row('3', null)],
      members,
      ownImages: {'1': 'own', '2': 'own', '3': ''},
    );
    expect(games.map((game) => game.imageUrl), ['shared', 'own', null]);
  });

  test('GIVEN games with the same name WHEN looking for the photo THEN the own one comes first', () {
    final boardGamesStore = server.data.boardGamesStore;
    const other = BoardGameDetails(id: '1', name: 'Inferno', thumbnailUrl: 'other');
    const mine = BoardGameDetails(id: '2', name: 'Inferno', thumbnailUrl: 'mine', isOwned: true);
    when(() => boardGamesStore.allBoardGames).thenReturn(ObservableList.of([other, mine]));
    expect(server.store.photoOf('Inferno'), 'mine');
    expect(server.store.photoOf('inferno ', gameId: '1', playPhoto: 'play'), 'mine');

    // Without an own one it's the game that was played
    when(() => boardGamesStore.allBoardGames).thenReturn(ObservableList.of([other]));
    expect(server.store.photoOf('Inferno', gameId: '1', playPhoto: 'play'), 'other');
    expect(server.store.photoOf('Inferno', gameId: '3', playPhoto: 'play'), 'play');
    expect(server.store.photoOf('Inferno'), 'other');
    expect(server.store.photoOf('Azul'), isNull);
  });

  test('GIVEN a session WHEN the app starts again THEN the user is still signed in', () async {
    await server.store.signIn('alex@example.com', 'password');
    final client = CommunityClient(server.fileService);
    await client.load();
    expect(client.userId, FakeCommunityServer.alexId);

    await server.store.signOut();
    final signedOutClient = CommunityClient(server.fileService);
    await signedOutClient.load();
    expect(signedOutClient.isSignedIn, isFalse);
  });

  test('GIVEN errors of the server WHEN they are shown THEN they are readable', () async {
    server.answers['/auth/v1/token'] =
        Response(jsonEncode({'code': 400, 'error_code': 'invalid_credentials'}), 400);
    await expectLater(
      server.store.signIn('a@b.c', 'wrong'),
      throwsMessage('Wrong email or password.'),
    );
    expect(server.store.isSignedIn, isFalse);

    server.answers['/auth/v1/signup'] = Response(jsonEncode({'id': 'x'}), 200);
    await expectLater(
      server.store.signUp('a@b.c', 'password'),
      throwsMessage(AppText.communityErrorConfirmEmail),
    );

    server.answers.clear();
    await server.store.signIn('a@b.c', 'password');
    server.answers['/rest/v1/rpc/join_with_code'] =
        Response(jsonEncode({'code': 'P0001', 'message': 'wrong_code'}), 400);
    await expectLater(
      server.store.joinWithCode('nope'),
      throwsMessage(AppText.communityErrors['wrong_code']!),
    );
  });

  test('GIVEN an old session WHEN sending several requests THEN it is refreshed only once',
      () async {
    server.answers['/auth/v1/token'] =
        Response(jsonEncode(FakeCommunityServer.session(expiresIn: 1, token: 'old')), 200);
    await server.client.signIn('a@b.c', 'password');
    server.answers.clear();
    server.requests.clear();

    await Future.wait([
      server.client.select('friendships', {'select': '*'}),
      server.client.select('game_tables', {'select': '*'}),
    ]);

    final refreshes =
        server.requests.where((request) => request.path.endsWith('token')).toList();
    expect(refreshes.single.body, {'refresh_token': 'refresh-old'});
    expect(server.requests.last.headers['authorization'], 'Bearer token');
  });

  test('GIVEN a session renewed in the background WHEN it expires THEN the new one is used',
      () async {
    server.answers['/auth/v1/token'] =
        Response(jsonEncode(FakeCommunityServer.session(expiresIn: 1, token: 'old')), 200);
    await server.client.signIn('a@b.c', 'password');
    server.answers.clear();
    final background = CommunityClient(server.fileService)..client = server.client.client;
    await background.load();
    await background.select('friendships', {'select': '*'});
    server.requests.clear();

    await server.client.select('friendships', {'select': '*'});
    expect(server.requests.map((request) => request.path), ['/rest/v1/friendships']);
    expect(server.requests.single.headers['authorization'], 'Bearer token');
  });

  test('GIVEN a session that ended WHEN refreshing THEN the user has to sign in again', () async {
    server.answers['/auth/v1/token'] =
        Response(jsonEncode(FakeCommunityServer.session(expiresIn: 1)), 200);
    server.answers['/rest/v1/profiles'] = Response('[]', 200);
    // The first load already needs a new session
    await server.client.signIn('a@b.c', 'password');
    await server.store.load();
    server.answers['/auth/v1/token'] = Response('{}', 400);
    await expectLater(
      server.store.refresh(),
      throwsMessage(AppText.communityErrorSignInAgain),
    );
    expect(server.store.isSignedIn, isFalse);
  });

  test('GIVEN no connection WHEN refreshing THEN the session is kept', () async {
    await server.store.signIn('a@b.c', 'password');
    server.client.client = MockClient((_) => throw ClientException('offline'));
    await expectLater(server.store.refresh(), throwsMessage(AppText.communityErrorOffline));
    expect(server.store.isSignedIn, isTrue);
    expect(server.store.communities, hasLength(1));
  });

  test('GIVEN the same game of two members WHEN loading a community THEN it is listed once',
      () async {
    await server.store.signIn('a@b.c', 'password');
    await server.store.loadCommunity(FakeCommunityServer.communityId);
    final details = server.store.details(FakeCommunityServer.communityId)!;

    expect(details.games.map((game) => game.name), ['Azul', 'Brass', 'Brass: More', 'Duel']);
    final brass = details.games[1];
    expect(brass.owners.map((owner) => owner.username), ['alex', 'blake']);
    expect(brass.isFor(5), isFalse);
    expect(details.code, 'A1B2C3D4E5');
    expect(details.tables.first.freeSeats, 3);
  });

  test('GIVEN invited players WHEN saving a table THEN they get invited to the new table',
      () async {
    await server.store.signIn('a@b.c', 'password');
    await server.store.saveTable(
      tableId: null,
      communityId: FakeCommunityServer.communityId,
      gameId: '1',
      gameName: 'Brass',
      startsAt: DateTime(2030, 1, 2, 16),
      location: '',
      notes: '',
      seats: 4,
      visibility: TableVisibility.hidden,
      invitedIds: {FakeCommunityServer.blakeId},
    );
    final saved = server.parametersOf('save_table')!;
    expect(saved['p_visibility'], 'hidden');
    expect(DateTime.parse(saved['p_starts_at'] as String), DateTime(2030, 1, 2, 16).toUtc());
    expect(server.parametersOf('invite_to_table'), {
      'p_table': 'new-table',
      'p_users': [FakeCommunityServer.blakeId],
    });
  });
}
