import 'package:board_games_companion/models/hive/player.dart';
import 'package:board_games_companion/stores/community_pictures_store.dart';
import 'package:board_games_companion/stores/player_photos_store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import '../mocks/fake_community_server.dart';
import '../mocks/player_statistics_test_data.dart';

void main() {
  const photo = 'assets/icons/eagle.png';
  final alex = PlayerStatisticsTestData.alex.copyWith(avatarImageUri: photo);
  final blake = PlayerStatisticsTestData.blake.copyWith(avatarImageUri: photo);
  final casey = PlayerStatisticsTestData.casey.copyWith(avatarImageUri: photo);

  late FakeCommunityServer server;
  late PlayerPhotosStore store;

  void use(List<Player> players) => when(() => server.data.playersStore.playersById)
      .thenReturn({for (final player in players) player.id: player});

  setUp(() async {
    server = FakeCommunityServer();
    await server.data.extrasStore.setMyPlayerId(alex.id);
    await server.data.extrasStore.setCommunityPlayer(FakeCommunityServer.blakeId, blake.id);
    use([alex, blake, casey]);
    store = PlayerPhotosStore(
      server.client,
      server.store,
      server.data.playersStore,
      server.data.playthroughsStore,
      server.data.extrasStore,
      server.fileService,
    )..shrink = (_) async => 'small picture';
  });

  Iterable<Map<String, dynamic>> sent() => server.requests
      .where((request) => request.path.endsWith('/share_player_photo'))
      .map((request) => request.body);

  test('GIVEN photos of players WHEN sharing THEN everybody but me is sent once', () async {
    await server.store.signIn('a@b.c', 'password');
    await store.update();
    expect(sent().map((body) => (body['p_key'], body['p_user'])).toSet(), {
      ('blake', FakeCommunityServer.blakeId),
      ('casey', null),
    });
    await store.update();
    expect(sent(), hasLength(2));

    // Without the photo it goes away
    use([alex, blake, PlayerStatisticsTestData.casey]);
    await store.update();
    expect(server.parametersOf('keep_player_photos'), {
      'p_keys': ['blake'],
    });
    expect(sent(), hasLength(2));
  });

  test('GIVEN photos of another phone WHEN there is none here THEN they show up', () async {
    server.hasPlayerPhotos = true;
    await server.store.signIn('a@b.c', 'password');
    await store.update();
    expect(remotePhotoOf(const Player(id: 'x', name: ' karim ')), isNotNull);
    expect(remotePhotoOf(const Player(id: 'x', name: 'Somebody')), isNull);
    // By the account, although the name is another one
    expect(remotePhotoOf(const Player(id: FakeCommunityServer.caseyId, name: 'Casey')), isNotNull);
    // The one on this phone comes first
    expect(remotePhotoOf(const Player(id: 'x', name: 'Karim', avatarImageUri: photo)), isNull);
  });
}
