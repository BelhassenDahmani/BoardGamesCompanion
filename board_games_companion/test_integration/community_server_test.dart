import 'dart:io';

import 'package:board_games_companion/models/community/community_models.dart';
import 'package:board_games_companion/models/play_stats_filter.dart';
import 'package:board_games_companion/pages/player_statistics/player_statistics_view_model.dart';
import 'package:board_games_companion/services/community_client.dart';
import 'package:board_games_companion/stores/community_media_store.dart';
import 'package:board_games_companion/stores/community_plays_store.dart';
import 'package:board_games_companion/stores/community_store.dart';
import 'package:board_games_companion/stores/player_extras_store.dart';
import 'package:board_games_companion/utilities/shared_plays_converter.dart';
import 'package:board_games_companion/utilities/video_link.dart';
import 'package:flutter_test/flutter_test.dart';

import '../test/mocks/player_statistics_test_data.dart';
import '../test/mocks/temporary_file_service.dart';

/// Runs against a real Supabase started by .github/workflows/community-server.yml.
void main() {
  const photo = 'https://cf.geekdo-images.com/a__thumb/img/b=/fit-in/200x150/pic1.jpg';
  final unique = DateTime.now().millisecondsSinceEpoch % 100000000;

  final playsStores = <CommunityStore, CommunityPlaysStore>{};
  final mediaStores = <CommunityStore, CommunityMediaStore>{};
  final extrasStores = <CommunityStore, PlayerExtrasStore>{};

  Future<CommunityStore> newUser(String name) async {
    final fileService = TemporaryFileService();
    final client = CommunityClient(fileService)
      ..baseUri = Uri.parse(Platform.environment['SUPABASE_URL']!)
      ..publishableKey = Platform.environment['SUPABASE_KEY']!;
    final data = PlayerStatisticsTestData()..ownAllGames(photo: photo);
    final store = CommunityStore(client, data.boardGamesStore, data.extrasStore);
    extrasStores[store] = data.extrasStore;
    mediaStores[store] = CommunityMediaStore(client, store, data.extrasStore, fileService);
    playsStores[store] = CommunityPlaysStore(
      client,
      store,
      data.playersStore,
      data.playthroughsStore,
      data.scoresStore,
      data.boardGamesStore,
      data.extrasStore,
      fileService,
    );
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
    await ann.setDisplayName(' Ann  Lee ');
    expect(ann.me!.name, 'Ann Lee');
    await bob.refresh();
    expect(bob.invites.single.invitedBy, 'Ann Lee');
    expect(bob.friends.single.name, 'Ann Lee');
    expect(bob.friends.single.username, ann.me!.username);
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

    // Plays
    await extrasStores[ann]!.setMyPlayerId(PlayerStatisticsTestData.alex.id);
    await playsStores[ann]!.link(bob.me!, PlayerStatisticsTestData.blake);
    await playsStores[ann]!.load(id);
    await playsStores[bob]!.load(id);
    final shared = playsStores[bob]!.of(id)!;
    expect(shared.isShared, isTrue);
    expect(shared.plays, hasLength(24));
    final statistics = PlayerStatisticsViewModel.shared(ConvertedSharedPlays(shared.plays));
    expect(
      statistics.statistics(statistics.player(bob.me!.id)!, const PlayStatsFilter())!.totalPlays,
      24,
    );
    await playsStores[ann]!.setShared(id, isShared: false);
    await playsStores[bob]!.load(id);
    expect(playsStores[bob]!.of(id)!.plays, isEmpty);

    // Photos
    final picture = File('assets/icons/eagle.png').readAsBytesSync();
    Future<void> addPhoto(CommunityStore store) => mediaStores[store]!.addPhoto(
          communityId: id,
          bytes: picture,
          gameId: '1',
          gameName: 'Azul',
          caption: 'Fun',
          takenAt: DateTime.now(),
          playerIds: {if (bob.me != null) bob.me!.id},
        );
    await addPhoto(bob);
    await addPhoto(bob);
    await mediaStores[ann]!.loadPhotos(id);
    final photos = mediaStores[ann]!.photosOf(id)!;
    expect(photos, hasLength(2));
    expect(photos.first.user, bob.me);
    expect((await mediaStores[ann]!.fileOf(photos.first)).readAsBytesSync(), picture);
    await expectLater(
      mediaStores[cat]!.deletePhoto(photos.first),
      throwsA(isA<CommunityException>()),
    );
    // The owner may
    await mediaStores[ann]!.deletePhoto(photos.first);
    expect(mediaStores[ann]!.photosOf(id), hasLength(1));
    final outsider = await newUser('dan');
    await expectLater(
      mediaStores[outsider]!.fileOf(photos.last),
      throwsA(isA<CommunityException>()),
    );

    // Guides
    await mediaStores[cat]!.addGuide(
      communityId: id,
      gameId: '1',
      gameName: 'Azul',
      link: VideoLink.tryParse('youtu.be/dQw4w9WgXcQ')!,
      title: 'How to play',
      language: 'fr',
    );
    await mediaStores[bob]!.loadAllGuides();
    final guide = mediaStores[bob]!.guidesFor('1', 'Azul').single;
    expect(guide.user, cat.me);
    await expectLater(
      mediaStores[bob]!.deleteGuide(guide),
      throwsA(isA<CommunityException>()),
    );
    await mediaStores[cat]!.deleteGuide(guide);
    expect(mediaStores[cat]!.guidesOf(id), isEmpty);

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
    await mediaStores[bob]!.deleteMyFiles();
    await bob.deleteAccount();
    expect(bob.isSignedIn, isFalse);
    await expectLater(
      bob.signIn('bob$unique@example.com', 'another-$unique'),
      throwsA(isA<CommunityException>()),
    );
    await ann.loadCommunity(id);
    expect(ann.details(id)!.members, hasLength(2));
    await expectLater(ann.checkCanDeleteAccount(), throwsA(isA<CommunityException>()));
    await expectLater(ann.deleteAccount(), throwsA(isA<CommunityException>()));
    await addPhoto(ann);
    await mediaStores[ann]!.deleteFilesOfCommunity(id);
    await ann.deleteCommunity(id);
    await ann.checkCanDeleteAccount();
    expect(ann.communities, isEmpty);
    await ann.deleteAccount();
  });
}
