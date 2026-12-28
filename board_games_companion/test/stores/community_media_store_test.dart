import 'dart:convert';
import 'dart:io';

import 'package:board_games_companion/services/community_client.dart';
import 'package:board_games_companion/utilities/video_link.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart';

import '../mocks/fake_community_server.dart';

void main() {
  late FakeCommunityServer server;

  setUp(() async {
    server = FakeCommunityServer();
    await server.store.signIn('a@b.c', 'password');
  });

  Future<void> addPhoto() => server.mediaStore.addPhoto(
        communityId: FakeCommunityServer.communityId,
        bytes: File('assets/icons/eagle.png').readAsBytesSync(),
        gameId: '1',
        gameName: 'Brass',
        caption: '',
        takenAt: DateTime(2026),
        playerIds: const {},
      );

  test('GIVEN a failing upload WHEN adding a photo THEN no empty photo is left', () async {
    server.answers['/storage/v1/object/photos/community-id/new-photo'] =
        Response(jsonEncode({'statusCode': '500', 'error': 'internal', 'message': 'no'}), 500);
    await expectLater(addPhoto(), throwsA(isA<CommunityException>()));
    expect(server.parametersOf('delete_photo'), {'p_photo': 'new-photo'});

    server.answers.clear();
    server.requests.clear();
    await addPhoto();
    expect(server.parametersOf('delete_photo'), isNull);
    expect(server.requests.last.headers['content-type'], startsWith('image/png'));
  });

  test('GIVEN a photo WHEN looking at it twice THEN it is downloaded once', () async {
    await server.mediaStore.loadPhotos(FakeCommunityServer.communityId);
    final photo = server.mediaStore.photosOf(FakeCommunityServer.communityId)!.first;
    server.requests.clear();
    await Future.wait([server.mediaStore.fileOf(photo), server.mediaStore.fileOf(photo)]);
    final file = await server.mediaStore.fileOf(photo);
    expect(server.requests, hasLength(1));

    await server.store.signOut();
    await Future<void>.delayed(const Duration(milliseconds: 100));
    expect(file.existsSync(), isFalse);
  });

  test('GIVEN a private guide WHEN adding it THEN it never leaves the phone', () async {
    await server.mediaStore.addGuide(
      communityId: null,
      gameId: '1',
      gameName: 'Brass',
      link: VideoLink.tryParse('youtu.be/dQw4w9WgXcQ')!,
      title: 'Mine',
      language: 'fr',
    );
    expect(server.parametersOf('add_guide'), isNull);
    await server.mediaStore.loadAllGuides();
    final guides = server.mediaStore.guidesFor('other-id', 'brass');
    expect(guides.map((guide) => guide.title), ['Mine', 'Brass in 10 minutes']);

    final extrasStore = server.data.extrasStore;
    await extrasStore.load();
    expect(extrasStore.guides.single.title, 'Mine');
    await server.mediaStore.deleteGuide(guides.first);
    expect(extrasStore.guides, isEmpty);
  });

  test('GIVEN an old server WHEN deleting the account THEN missing photos are no problem',
      () async {
    server.answers['/rest/v1/photos'] =
        Response(jsonEncode({'code': 'PGRST205', 'message': 'not found'}), 404);
    await server.mediaStore.deleteMyFiles();
  });
}
