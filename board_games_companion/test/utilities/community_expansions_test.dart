import 'package:board_games_companion/models/community/community_models.dart';
import 'package:board_games_companion/models/hive/board_game_details.dart';
import 'package:board_games_companion/models/hive/board_game_expansion.dart';
import 'package:board_games_companion/utilities/community_expansions.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  CommunityGame game(String id, String name, {bool isExpansion = false, Set<String>? bases}) =>
      CommunityGame(
        id: id,
        name: name,
        owners: const [],
        ids: {id},
        isExpansion: isExpansion,
        baseGameIds: bases ?? const {},
      );

  test('GIVEN expansions WHEN looking for their base games THEN the best hint counts', () {
    final expansions = expansionsByBaseGame(
      [
        game('1', 'Abyss'),
        game('2', 'Arcs'),
        game('3', 'Brass'),
        game('4', 'Brass: Birmingham'),
        game('5', 'Abyss: Leviathan', isExpansion: true),
        game('6', 'Blighted Reach', isExpansion: true),
        game('7', 'Brass: Birmingham - Extra', isExpansion: true),
        game('8', 'Abyssal Depths', isExpansion: true),
        game('9', 'Abyss: Kraken', isExpansion: true, bases: {'2'}),
      ],
      const {
        '2': BoardGameDetails(
          id: '2',
          name: 'Arcs',
          expansions: [BoardGameExpansion(id: '6', name: 'Blighted Reach')],
        ),
      },
    );
    expect(
      expansions.map((id, games) => MapEntry(id, games.map((game) => game.id).toList())),
      {
        '1': ['5'],
        '2': ['6', '9'],
        '4': ['7'],
      },
    );
  });
}
