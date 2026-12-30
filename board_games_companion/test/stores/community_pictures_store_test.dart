import 'package:board_games_companion/models/hive/player.dart';
import 'package:mocktail/mocktail.dart';
import 'dart:convert';
import 'dart:io';

import 'package:board_games_companion/models/community/community_models.dart';
import 'package:board_games_companion/models/player_profile_statistics.dart';
import 'package:board_games_companion/stores/community_pictures_store.dart';
import 'package:board_games_companion/utilities/game_champions_calculator.dart';
import 'package:board_games_companion/utilities/picture_shrinker.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;

import '../mocks/fake_community_server.dart';
import '../mocks/player_statistics_test_data.dart';

void main() {
  late FakeCommunityServer server;

  setUp(() => server = FakeCommunityServer());

  int callsOf(String function) =>
      server.requests.where((request) => request.path.endsWith('/$function')).length;

  test('GIVEN a name changed on the phone WHEN signed in THEN the others get it once', () async {
    await server.data.extrasStore.setMyPlayerId(PlayerStatisticsTestData.alex.id);
    await server.store.signIn('a@b.c', 'password');
    expect(server.parametersOf('set_display_name'), {'p_name': 'Alex'});
    expect(server.store.me!.name, 'Alex');
    expect(server.store.me!.username, 'alex');
    await server.store.refresh();
    expect(callsOf('set_display_name'), 1);
    // Without a photo there is nothing to send
    expect(callsOf('set_picture'), 0);
  });

  test('GIVEN a photo WHEN signed in THEN it is sent once, or the user learns why not', () async {
    Player withPhoto(String fileName, String uri) =>
        PlayerStatisticsTestData.alex.copyWith(avatarFileName: fileName, avatarImageUri: uri);
    void use(Player player) =>
        when(() => server.data.playersStore.playersById).thenReturn({player.id: player});

    use(withPhoto('photo.png', 'assets/icons/eagle.png'));
    await server.data.extrasStore.setMyPlayerId(PlayerStatisticsTestData.alex.id);
    server.knowsPictures = false;
    await server.store.signIn('a@b.c', 'password');
    expect(callsOf('set_picture'), 0);
    expect(myPhotoStatus.value, PhotoStatus.serverOutdated);
    // Until then the user sees the one on this phone
    expect(localPhotoOf(FakeCommunityServer.alexId), 'assets/icons/eagle.png');

    server.knowsPictures = true;
    await server.store.refresh();
    await server.store.refresh();
    expect(callsOf('set_picture'), 1);
    expect(server.parametersOf('set_picture')!['p_image'], 'small picture');
    expect(myPhotoStatus.value, PhotoStatus.sent);

    // It used to count as sent
    server.picturesStore.shrink = (_) async => null;
    use(withPhoto('broken.heic', 'assets/icons/eagle.png'));
    await server.store.refresh();
    expect(callsOf('set_picture'), 1);
    expect(myPhotoStatus.value, PhotoStatus.unreadable);
  });

  test('GIVEN no player for the user WHEN signed in THEN the name stays', () async {
    await server.store.signIn('a@b.c', 'password');
    expect(callsOf('set_display_name'), 0);
  });

  test('GIVEN a picture WHEN loading THEN it is asked for once', () async {
    server.pictureId = 'logo';
    await server.store.signIn('a@b.c', 'password');
    expect(communityPictures['logo'], isNotNull);
    await server.store.loadCommunity(FakeCommunityServer.communityId);
    expect(callsOf('pictures'), 1);
  });

  test('GIVEN a big picture WHEN shrinking THEN a small square JPEG is left', () {
    final picture = shrinkPictureNow(File('assets/icons/eagle.png').readAsBytesSync())!;
    // What the server checks
    expect(picture, startsWith('/9j/'));
    expect(picture.length, inInclusiveRange(100, 150000));
    final image = img.decodeJpg(base64Decode(picture))!;
    expect((image.width, image.height), (256, 256));
    expect(shrinkPictureNow(utf8.encode('not a picture')), isNull);
  });

  test('GIVEN records WHEN counting the missing wins THEN the crown needs 3 plays and 60%', () {
    expect(missingWinsOf(const WinRecord(wins: 3, plays: 4)), 0);
    expect(missingWinsOf(const WinRecord(wins: 1, plays: 1)), 2);
    expect(missingWinsOf(const WinRecord(plays: 1)), 2);
    expect(missingWinsOf(const WinRecord(wins: 2, plays: 4)), 2);
  });

  test('GIVEN users WHEN looking somebody up THEN the photo comes along', () async {
    server.pictureId = 'photo';
    await server.store.signIn('a@b.c', 'password');
    final CommunityUser? blake = server.store.user(FakeCommunityServer.blakeId);
    expect(blake?.pictureId, 'photo');
  });
}
