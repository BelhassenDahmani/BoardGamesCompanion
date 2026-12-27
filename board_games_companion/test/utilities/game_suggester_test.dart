import 'package:board_games_companion/models/hive/board_game_details.dart';
import 'package:board_games_companion/models/hive/playthrough.dart';
import 'package:board_games_companion/utilities/game_suggester.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  BoardGameDetails game(
    String id, {
    int? minPlayers = 2,
    int? maxPlayers = 4,
    int? maxPlaytime,
    bool isOwned = true,
    bool isFriends = false,
    num? avgWeight,
  }) =>
      BoardGameDetails(
        id: id,
        name: id,
        isOwned: isOwned,
        isFriends: isFriends,
        minPlayers: minPlayers,
        maxPlayers: maxPlayers,
        maxPlaytime: maxPlaytime,
        avgWeight: avgWeight,
      );

  var nextId = 0;
  Playthrough play(String gameId, List<String> players, {int day = 1, int minutes = 60}) {
    final start = DateTime(2025, 1, day, 20);
    return Playthrough(
      id: '${nextId++}',
      boardGameId: gameId,
      playerIds: players,
      scoreIds: const [],
      startDate: start,
      endDate: start.add(Duration(minutes: minutes)),
    );
  }

  List<GameSuggestion> suggest(
    List<BoardGameDetails> games,
    SuggestionCriteria criteria, {
    List<Playthrough> plays = const [],
    List<BoardGameDetails> expansions = const [],
    SuggestionsSort sort = SuggestionsSort.longestAgo,
  }) =>
      suggestGames(
        boardGames: games,
        finishedPlaythroughs: plays,
        ownedExpansionsOf: (_) => expansions,
        criteria: criteria,
        sort: sort,
      );

  List<String> ids(List<GameSuggestion> suggestions) =>
      suggestions.map((suggestion) => suggestion.boardGame.id).toList();

  const fourPlayers = SuggestionCriteria(playerIds: {'a', 'b', 'c'}, guests: 1);

  test('GIVEN four players WHEN suggesting THEN only games for four are left', () {
    final games = [
      game('duel', maxPlayers: 2),
      game('party', minPlayers: 5, maxPlayers: 9),
      game('fits'),
      game('unknown', minPlayers: null, maxPlayers: null),
      game('friend', isOwned: false, isFriends: true),
      game('wishlist', isOwned: false),
    ];
    expect(ids(suggest(games, fourPlayers)), ['fits', 'friend', 'unknown']);
    expect(ids(suggest(games, fourPlayers.copyWith(isOnlyOwned: true))), ['fits', 'unknown']);
  });

  test('GIVEN an expansion for more players WHEN there are too many THEN it is needed', () {
    final suggestion = suggest(
      [game('small', maxPlayers: 3)],
      fourPlayers,
      expansions: [game('more', maxPlayers: 5)],
    ).single;
    expect(suggestion.neededExpansions.single.id, 'more');
  });

  test('GIVEN a game played by more than the box says WHEN suggesting THEN it still fits', () {
    final plays = [
      play('made-up', ['a', 'b', 'c', 'd'])
    ];
    final games = [game('made-up', minPlayers: 1, maxPlayers: 1)];
    expect(suggest(games, fourPlayers, plays: plays), hasLength(1));
    expect(suggest(games, fourPlayers), isEmpty);
  });

  test('GIVEN recorded plays WHEN there is little time THEN they matter more than the box', () {
    final plays = [
      play('slow', ['a', 'b'], minutes: 150),
      play('slow', ['a', 'b'], minutes: 170),
      // Never stopped
      play('slow', ['a', 'b'], minutes: 60 * 40),
      play('quick', ['a', 'b'], minutes: 40),
      play('quick', ['a', 'b'], minutes: 30),
    ];
    final games = [game('slow', maxPlaytime: 60), game('quick', maxPlaytime: 120)];
    const criteria = SuggestionCriteria(playerIds: {'a', 'b'});
    final results = suggest(games, criteria.copyWith(maxMinutes: () => 60), plays: plays);
    expect(ids(results), ['quick']);
    expect(results.single.isMeasured, isTrue);
  });

  test('GIVEN plays WHEN sorting THEN games never played together go first', () {
    final plays = [
      play('recent', ['a', 'b'], day: 20),
      play('old', ['a', 'b'], day: 2),
      play('known', ['a', 'x']),
    ];
    final games = [game('recent'), game('old'), game('new'), game('known')];
    const criteria = SuggestionCriteria(playerIds: {'a', 'b'});
    expect(ids(suggest(games, criteria, plays: plays)), ['known', 'new', 'old', 'recent']);
    expect(
      ids(suggest(games, criteria.copyWith(isOnlyNeverTogether: true), plays: plays)),
      ['known', 'new'],
    );
  });

  test('GIVEN complexity WHEN filtering THEN unknown ones are left out', () {
    final games = [game('light', avgWeight: 1.5), game('heavy', avgWeight: 3.8), game('unknown')];
    expect(
      ids(suggest(games, fourPlayers.copyWith(complexity: GameComplexity.heavy))),
      ['heavy'],
    );
  });

  test('GIVEN several suggestions WHEN asking for another THEN it is a different one', () {
    final suggestions = suggest([game('one'), game('two')], fourPlayers);
    for (var i = 0; i < 20; i++) {
      final another = pickRandomSuggestion(suggestions, except: suggestions.first);
      expect(another.boardGame.id, 'two');
    }
  });
}
