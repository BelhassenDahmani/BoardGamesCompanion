import 'package:board_games_companion/models/hive/board_game_details.dart';
import 'package:board_games_companion/models/hive/no_score_game_result.dart';
import 'package:board_games_companion/models/hive/player.dart';
import 'package:board_games_companion/models/hive/playthrough.dart';
import 'package:board_games_companion/models/hive/playthrough_note.dart';
import 'package:board_games_companion/models/hive/score.dart';
import 'package:board_games_companion/models/hive/score_game_results.dart';
import 'package:board_games_companion/common/enums/playthrough_status.dart';
import 'package:board_games_companion/services/player_service.dart';
import 'package:board_games_companion/services/playthroughs_service.dart';
import 'package:board_games_companion/services/score_service.dart';
import 'package:board_games_companion/stores/community_plays_store.dart';
import 'package:board_games_companion/stores/players_store.dart';
import 'package:board_games_companion/stores/playthroughs_store.dart';
import 'package:board_games_companion/stores/scores_store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:mobx/mobx.dart' show ObservableMap;
import 'package:mocktail/mocktail.dart';

import '../mocks/fake_community_server.dart';

/// With the real database, on a phone that has no plays yet.
void main() {
  late FakeCommunityServer server;
  late PlayersStore playersStore;
  late PlaythroughsStore playthroughsStore;
  late ScoresStore scoresStore;
  late PlaythroughService playthroughService;
  late CommunityPlaysStore store;

  setUpAll(() {
    registerFallbackValue(const BoardGameDetails(id: '', name: ''));
    Hive
      ..registerAdapter(PlayerAdapter())
      ..registerAdapter(PlaythroughAdapter())
      ..registerAdapter(PlaythroughStatusAdapter())
      ..registerAdapter(PlaythroughNoteAdapter())
      ..registerAdapter(ScoreAdapter())
      ..registerAdapter(ScoreGameResultAdapter())
      ..registerAdapter(ScoreTiebreakerTypeAdapter())
      ..registerAdapter(NoScoreGameResultAdapter())
      ..registerAdapter(CooperativeGameResultAdapter());
  });

  setUp(() async {
    server = FakeCommunityServer()
      ..recorderId = FakeCommunityServer.blakeId
      ..note = 'Close game';
    final games = ObservableMap.of(<String, BoardGameDetails>{});
    when(() => server.data.boardGamesStore.allBoardGamesMap).thenReturn(games);
    when(() => server.data.boardGamesStore.addOrUpdateBoardGame(any()))
        .thenAnswer((invocation) async {
      final game = invocation.positionalArguments.single as BoardGameDetails;
      games[game.id] = game;
    });
    Hive.init(server.fileService.directory.path);
    // One for everybody, like in the app
    final scoreService = ScoreService(Hive);
    scoresStore = ScoresStore(scoreService);
    playthroughService = PlaythroughService(Hive, scoreService);
    playersStore = PlayersStore(PlayerService(Hive, server.fileService));
    playthroughsStore = PlaythroughsStore(playthroughService, scoresStore);
    store = CommunityPlaysStore(
      server.client,
      server.store,
      playersStore,
      playthroughsStore,
      scoresStore,
      server.data.boardGamesStore,
      server.data.extrasStore,
      server.fileService,
    );
    await playersStore.loadPlayers();
    await scoresStore.loadScores();
    await playthroughsStore.loadPlaythroughs();
    await server.store.signIn('alex@example.com', 'password');
  });

  tearDown(() async {
    // The app reports it, which doesn't work in a test
    expect(playthroughService.lastError, isNull);
    await Hive.close();
  });

  Set<String?> namesOf(Playthrough playthrough) =>
      playthrough.playerIds.map((id) => playersStore.playersById[id]?.name).toSet();

  test('GIVEN an empty phone WHEN importing THEN every play is saved', () async {
    await store.loadAll();
    expect(await store.importPlays(store.playsToImport), 0);
    expect(playthroughsStore.finishedPlaythroughs, hasLength(8));
    expect(namesOf(playthroughsStore.playthroughs.first), {'alex', 'blake', 'Karim'});
    expect(scoresStore.scores, hasLength(24));
    expect(playthroughsStore.playthroughs.last.notes, isNotNull);
  });

  test('GIVEN somebody linked to my player WHEN importing THEN they get their own', () async {
    const me = Player(id: 'me', name: 'Alex');
    await playersStore.createOrUpdatePlayer(me);
    // Like an older version has left it
    await server.data.extrasStore.setMyPlayerId(me.id);
    await server.data.extrasStore.setCommunityPlayer(FakeCommunityServer.blakeId, me.id);
    await store.loadAll();
    expect(await store.importPlays(store.playsToImport), 0);
    expect(playthroughsStore.finishedPlaythroughs, hasLength(8));
    for (final playthrough in playthroughsStore.finishedPlaythroughs) {
      expect(playthrough.playerIds.first, me.id);
      expect(namesOf(playthrough), {'Alex', 'blake', 'Karim'});
    }
    expect(
      server.data.extrasStore.communityPlayers[FakeCommunityServer.blakeId],
      isNot(me.id),
    );
  });
}
