import 'package:board_games_companion/models/community/plays_sharing.dart';
import 'dart:convert';
import 'dart:io';

import 'package:board_games_companion/pages/community/community_setup.dart';
import 'package:board_games_companion/utilities/picture_shrinker.dart';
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
import 'package:http/http.dart' as http;

import '../test/mocks/player_statistics_test_data.dart';
import '../test/mocks/temporary_file_service.dart';

/// Runs against a real Supabase started by .github/workflows/community-server.yml.
void main() {
  const photo = 'https://cf.geekdo-images.com/a__thumb/img/b=/fit-in/200x150/pic1.jpg';
  final unique = DateTime.now().millisecondsSinceEpoch % 100000000;

  final playsStores = <CommunityStore, CommunityPlaysStore>{};
  final mediaStores = <CommunityStore, CommunityMediaStore>{};
  final clients = <CommunityStore, CommunityClient>{};
  final extrasStores = <CommunityStore, PlayerExtrasStore>{};

  Future<CommunityStore> newUser(String name) async {
    final fileService = TemporaryFileService();
    final client = CommunityClient(fileService)
      ..baseUri = Uri.parse(Platform.environment['SUPABASE_URL']!)
      ..publishableKey = Platform.environment['SUPABASE_KEY']!;
    final data = PlayerStatisticsTestData()..ownAllGames(photo: photo);
    final store = CommunityStore(client, data.boardGamesStore, data.extrasStore);
    clients[store] = client;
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

  /// From the mailbox that comes with the local Supabase, which gets every email.
  Future<String> readCode(String email) async {
    Future<Json> get(String path) async => jsonDecode(
          (await http.get(Uri.parse('http://127.0.0.1:54324/api/v1/$path'))).body,
        ) as Json;
    for (var i = 0; i < 20; i++) {
      final messages = (await get('search?query=${Uri.encodeComponent('to:$email')}'))['messages']
          as List<dynamic>;
      if (messages.isNotEmpty) {
        final message = await get('message/${(messages.first as Json)['ID']}');
        final content = '${message['HTML']} ${message['Text']}';
        return RegExp(r'\b\d{6,8}\b').firstMatch(content)?.group(0) ??
            fail('No code in "$content"');
      }
      await Future<void>.delayed(const Duration(milliseconds: 500));
    }
    fail('No email for $email');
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

    // The logo and the photos
    final smallPicture =
        shrinkPictureNow(File('assets/icons/eagle.png').readAsBytesSync())!;
    await ann.setPicture(smallPicture, communityId: id);
    await bob.setPicture(smallPicture);
    await cat.refresh();
    expect(cat.communities.single.members, hasLength(3));
    final pictures = await clients[cat]!.select('pictures', {
      'id': 'in.(${cat.pictureIds.join(',')})',
      'select': 'id,image',
    });
    expect(pictures, hasLength(2));
    expect(pictures.first['image'], smallPicture);
    await expectLater(
      cat.setPicture(smallPicture, communityId: id),
      throwsA(isA<CommunityException>().having((e) => e.code, 'code', 'not_owner')),
    );
    expect(needsPlaysQuestion(cat.communities.single), isTrue);
    await cat.setSharesAllPlays(id, isShared: true);
    expect(cat.communities.single.sharesAllPlays, isTrue);

    // The token for BGG
    Future<List<Json>> tokensOf(CommunityStore store) =>
        clients[store]!.select('community_tokens', {'select': 'token'});
    await clients[ann]!.call('share_token', {'p_community': id, 'p_token': 'a-long-token'});
    expect((await tokensOf(cat)).single['token'], 'a-long-token');
    await expectLater(
      clients[cat]!.call('share_token', {'p_community': id, 'p_token': 'another-token'}),
      throwsA(isA<CommunityException>().having((e) => e.code, 'code', 'not_owner')),
    );

    // Plays
    await extrasStores[ann]!.setMyPlayerId(PlayerStatisticsTestData.alex.id);
    await playsStores[ann]!.link(bob.me!, PlayerStatisticsTestData.blake);
    await playsStores[ann]!.load(id);
    await playsStores[bob]!.load(id);
    final shared = playsStores[bob]!.of(id)!;
    expect(shared.isShared, isTrue);
    expect(shared.plays, hasLength(24));
    // Casey has no account
    final guests = shared.plays.expand((play) => play.players).map((player) => player.guestName);
    expect(guests, contains(PlayerStatisticsTestData.casey.name));
    expect(shared.plays.every((play) => play.notes != null && play.expansions != null), isTrue);
    final statistics = PlayerStatisticsViewModel.shared(ConvertedSharedPlays(shared.plays));
    expect(
      statistics.statistics(statistics.player(bob.me!.id)!, const PlayStatsFilter())!.totalPlays,
      24,
    );
    // The photos of the players, for whoever sees the plays
    Future<List<Json>> photosFor(CommunityStore store) =>
        clients[store]!.select('player_photos', {'select': 'name,user_id,image'});
    for (var i = 0; i < 2; i++) {
      await clients[ann]!.call('share_player_photo', {
        'p_key': 'casey',
        'p_name': 'Casey',
        'p_user': null,
        'p_image': smallPicture,
      });
    }
    await clients[ann]!.call('share_player_photo', {
      'p_key': 'blake',
      'p_name': 'Blake',
      'p_user': bob.me!.id,
      'p_image': smallPicture,
    });
    expect(await photosFor(bob), hasLength(2));
    await clients[ann]!.call('keep_player_photos', {
      'p_keys': ['blake'],
    });
    expect((await photosFor(bob)).single['user_id'], bob.me!.id);
    await expectLater(
      clients[ann]!.call('share_player_photo', {
        'p_key': 'x',
        'p_name': 'x',
        'p_user': null,
        'p_image': 'no picture',
      }),
      throwsA(isA<CommunityException>().having((e) => e.code, 'code', 'invalid_picture')),
    );

    await playsStores[ann]!.setSharing(id, PlaysSharing.nothing);
    expect(await photosFor(bob), isEmpty);
    expect(await photosFor(ann), hasLength(1));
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
    expect(await tokensOf(outsider), isEmpty);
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

    // Votes
    final later = DateTime.now().add(const Duration(days: 9));
    GameTable openFor(CommunityStore store) => store.table(open.id)!;
    await ann.loadCommunity(id);
    await ann.setTableOptions(openFor(ann), TableVoteKind.date, [
      TableOption.date(openFor(ann).startsAt),
      TableOption.date(later),
    ]);
    await ann.setTableOptions(openFor(ann), TableVoteKind.game, const [
      TableOption.game('Azul', gameId: '1'),
      TableOption.game('Duel'),
    ]);
    await cat.loadCommunity(id);
    final dates = openFor(cat).optionsFor(TableVoteKind.date);
    expect(dates, hasLength(2));
    await cat.vote(openFor(cat), dates.last, isFor: true);
    await cat.vote(openFor(cat), dates.first, isFor: true);
    await cat.vote(openFor(cat), dates.first, isFor: false);
    // Bob isn't coming anymore
    await expectLater(
      bob.vote(open, dates.last, isFor: true),
      throwsA(isA<CommunityException>().having((e) => e.code, 'code', 'not_at_table')),
    );
    await expectLater(
      cat.chooseOption(open, dates.last),
      throwsA(isA<CommunityException>().having((e) => e.code, 'code', 'not_host')),
    );
    // Cat proposes something else, but not twice, and Bob can't
    await cat.proposeOption(openFor(cat), const TableOption.game(' Root ', gameId: '7'));
    await cat.proposeOption(openFor(cat), const TableOption.game('ROOT'));
    await cat.proposeOption(openFor(cat), const TableOption.game('Inis'));
    TableOption gameOf(CommunityStore store, String name) => openFor(store)
        .optionsFor(TableVoteKind.game)
        .firstWhere((option) => option.gameName == name);
    expect(openFor(cat).optionsFor(TableVoteKind.game), hasLength(4));
    expect(gameOf(cat, 'Root').proposedBy, cat.me!.id);
    expect(gameOf(cat, 'Root').voters.single.id, cat.me!.id);
    await expectLater(
      bob.proposeOption(open, const TableOption.game('Catan')),
      throwsA(isA<CommunityException>().having((e) => e.code, 'code', 'not_at_table')),
    );
    await cat.withdrawOption(openFor(cat), gameOf(cat, 'Inis'));
    await ann.loadCommunity(id);
    await ann.vote(openFor(ann), gameOf(ann, 'Root'), isFor: true);
    await expectLater(
      cat.withdrawOption(open, gameOf(ann, 'Root')),
      throwsA(isA<CommunityException>().having((e) => e.code, 'code', 'option_has_votes')),
    );
    await cat.loadCommunity(id);
    expect(openFor(cat).optionsFor(TableVoteKind.game), hasLength(3));
    await ann.loadCommunity(id);
    expect(
      openFor(ann).optionsFor(TableVoteKind.date).map((option) => option.voters),
      [isEmpty, [cat.me]],
    );
    await ann.chooseOption(openFor(ann), openFor(ann).optionsFor(TableVoteKind.date).last);
    await ann.chooseOption(
      openFor(ann),
      gameOf(ann, 'Duel'),
      maxSeats: 2,
    );
    await cat.loadCommunity(id);
    expect(openFor(cat).startsAt.difference(later).inSeconds, 0);
    expect(openFor(cat).gameName, 'Duel');
    expect(openFor(cat).options, isEmpty);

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
    final email = 'bob$unique@example.com';
    await bob.requestPasswordCode(email);
    await bob.requestPasswordCode('nobody$unique@example.com');
    final code = await readCode(email);
    await expectLater(
      bob.resetPassword(email, code == '123456' ? '654321' : '123456', 'forgotten-$unique'),
      throwsA(isA<CommunityException>().having((e) => e.code, 'code', 'otp_expired')),
    );
    expect(bob.isSignedIn, isFalse);
    await bob.resetPassword(email, ' $code ', 'forgotten-$unique');
    expect(bob.me!.username, 'bob$unique');
    await bob.signOut();
    await bob.signIn(email, 'forgotten-$unique');
    await mediaStores[bob]!.deleteMyFiles();
    await bob.deleteAccount();
    expect(bob.isSignedIn, isFalse);
    await expectLater(
      bob.signIn(email, 'forgotten-$unique'),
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
