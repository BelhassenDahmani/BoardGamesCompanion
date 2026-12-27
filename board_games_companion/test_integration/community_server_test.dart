import 'dart:io';

import 'package:board_games_companion/models/community/community_models.dart';
import 'package:board_games_companion/services/community_client.dart';
import 'package:board_games_companion/stores/community_store.dart';
import 'package:flutter_test/flutter_test.dart';

import '../test/mocks/player_statistics_test_data.dart';
import '../test/mocks/temporary_file_service.dart';

/// Runs against a real Supabase started by .github/workflows/community-server.yml.
void main() {
  const photo = 'https://cf.geekdo-images.com/a__thumb/img/b=/fit-in/200x150/pic1.jpg';
  final unique = DateTime.now().millisecondsSinceEpoch % 100000000;

  Future<CommunityStore> newUser(String name) async {
    final client = CommunityClient(TemporaryFileService())
      ..baseUri = Uri.parse(Platform.environment['SUPABASE_URL']!)
      ..publishableKey = Platform.environment['SUPABASE_KEY']!;
    final data = PlayerStatisticsTestData()..ownAllGames(photo: photo);
    final store = CommunityStore(client, data.boardGamesStore);
    await store.signUp('$name$unique@example.com', 'password-$unique');
    expect(store.isLoaded, isTrue);
    expect(store.me, isNull);
    await store.createProfile('$name$unique');
    expect(store.me!.username, '$name$unique');
    return store;
  }

  test('GIVEN three accounts WHEN they plan a game THEN everybody sees what they should', () async {
    final ann = await newUser('ann');
    final bob = await newUser('bob');
    final cat = await newUser('cat');

    // Friends
    await ann.sendFriendRequest(bob.me!.username);
    await bob.refresh();
    expect(bob.friendships.single.isSentByMe, isFalse);
    await bob.acceptFriend(ann.me!.id);
    await ann.refresh();
    expect(ann.friends.single.username, bob.me!.username);

    // Community
    await ann.createCommunity('TNDice');
    final id = ann.communities.single.id;
    await ann.inviteToCommunity(id, bob.me!.username);
    expect(ann.details(id)!.invited.single, bob.me);
    await bob.refresh();
    expect(bob.invites.single.communityName, 'TNDice');
    expect(bob.invites.single.invitedBy, ann.me!.username);
    await bob.answerInvite(id, isAccepted: true);
    await cat.joinWithCode(ann.details(id)!.code!);
    await cat.loadCommunity(id);
    expect(cat.details(id)!.members, hasLength(3));
    expect(cat.details(id)!.code, isNull);
    expect(cat.details(id)!.games, hasLength(4));
    expect(cat.details(id)!.games.first.owners, hasLength(3));
    expect(cat.details(id)!.games.map((game) => game.imageUrl), contains(photo));
    await cat.setSharesGames(id, sharesGames: false);
    expect(cat.details(id)!.games.first.owners, hasLength(2));

    // Tables
    Future<void> plan(String name, TableVisibility visibility, Set<String> invitedIds) =>
        ann.saveTable(
          tableId: null,
          communityId: id,
          gameId: null,
          gameName: name,
          startsAt: DateTime.now().add(const Duration(days: 2)),
          location: 'Tunis',
          notes: '',
          seats: 2,
          visibility: visibility,
          invitedIds: invitedIds,
        );
    await plan('Open', TableVisibility.open, {});
    await plan('Hidden', TableVisibility.hidden, {bob.me!.id});
    await cat.loadCommunity(id);
    expect(cat.details(id)!.tables.map((table) => table.gameName), ['Open']);
    await bob.loadCommunity(id);
    expect(bob.details(id)!.tables, hasLength(2));

    final open = cat.details(id)!.tables.single;
    await bob.joinTable(open);
    await cat.joinTable(open);
    expect(cat.table(open.id)!.statusOf(cat.me!.id), TablePlayerStatus.waiting);
    await bob.leaveTable(open);
    await cat.refresh();
    await cat.loadCommunity(id);
    expect(cat.table(open.id)!.statusOf(cat.me!.id), TablePlayerStatus.joined);
    await expectLater(bob.cancelTable(open), throwsA(isA<CommunityException>()));
    await ann.cancelTable(open);
    expect(ann.details(id)!.tables.where((table) => table.isCancelled), hasLength(1));

    // Accounts
    await bob.changePassword('another-$unique');
    await bob.signOut();
    await expectLater(
      bob.signIn('bob$unique@example.com', 'password-$unique'),
      throwsA(isA<CommunityException>()
          .having((e) => e.message, 'message', 'Wrong email or password.')),
    );
    await bob.signIn('bob$unique@example.com', 'another-$unique');
    await bob.deleteAccount();
    expect(bob.isSignedIn, isFalse);
    await expectLater(
      bob.signIn('bob$unique@example.com', 'another-$unique'),
      throwsA(isA<CommunityException>()),
    );
    await ann.loadCommunity(id);
    expect(ann.details(id)!.members, hasLength(2));
    await expectLater(ann.deleteAccount(), throwsA(isA<CommunityException>()));
    await ann.deleteCommunity(id);
    expect(ann.communities, isEmpty);
    await ann.deleteAccount();
  });
}
