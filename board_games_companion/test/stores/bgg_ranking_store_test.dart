import 'package:board_games_companion/common/bgg_best_games.dart';
import 'package:board_games_companion/stores/bgg_ranking_store.dart';
import 'package:clock/clock.dart';
import 'package:flutter_test/flutter_test.dart';

import '../mocks/fake_bgg_ranking.dart';

void main() {
  late FakeBggRanking bgg;

  setUp(() => bgg = FakeBggRanking());

  test('GIVEN a new game among the best WHEN loading THEN it has its place', () async {
    final store = bgg.createStore();
    await store.load([FakeBggRanking.newGameId, 'unranked']);
    expect(store.failure, isNull);
    expect(store.bestGames, hasLength(BggRankingStore.numberOfGames));
    expect(store.bestGames[4].id, FakeBggRanking.newGameId);
    expect([for (final game in store.bestGames) game.rank], [for (var i = 1; i <= 100; i++) i]);
    expect(store.bestGames.first.isCoop, isTrue);
    expect(store.bestGames.first.rating, 8.6);
    expect(bgg.requests.every((ids) => ids.length <= 20), isTrue);
  });

  test('GIVEN a game that the app does not know WHEN loading THEN there is no ranking', () async {
    final store = bgg.createStore();
    await store.load([]);
    expect(store.failure, RankingFailure.incomplete);
    expect(store.bestGames, isEmpty);
  });

  test('GIVEN a complete ranking WHEN the next one is not THEN the complete one stays', () async {
    final store = bgg.createStore();
    await store.load([FakeBggRanking.newGameId]);
    bgg.idOfNewGame = 'nobody knows';
    await store.refresh([]);
    expect(store.failure, RankingFailure.incomplete);
    expect(store.bestGames, hasLength(100));
    expect(store.bestGames[4].id, FakeBggRanking.newGameId);
  });

  test('GIVEN a game from far behind WHEN loading THEN a wider search finds it', () async {
    bgg.idOfNewGame = bggBestGameIds[450];
    final store = bgg.createStore();
    await store.load([]);
    expect(store.failure, isNull);
    expect(store.bestGames[4].id, bggBestGameIds[450]);
  });

  test('GIVEN a ranking WHEN opening it again THEN BGG is asked once a week', () async {
    await bgg.createStore().load([FakeBggRanking.newGameId]);
    bgg.requests.clear();

    final store = bgg.createStore();
    await store.load([]);
    expect(bgg.requests, isEmpty);
    expect(store.bestGames, hasLength(100));

    final nextWeek = clock.now().add(const Duration(days: 8));
    await withClock(Clock.fixed(nextWeek), () => store.load([]));
    expect(bgg.requests, isNotEmpty);
    // The new game was found the week before
    expect(store.bestGames[4].id, FakeBggRanking.newGameId);
    expect(store.updatedAt, nextWeek);
  });

  test('GIVEN no access WHEN refreshing THEN the old ranking stays', () async {
    final store = bgg.createStore();
    await store.load([FakeBggRanking.newGameId]);
    bgg.isBroken = true;
    await store.refresh([]);
    expect(store.failure, RankingFailure.noAnswer);
    expect(store.progress, isNull);
    expect(store.bestGames, hasLength(100));
  });
}
