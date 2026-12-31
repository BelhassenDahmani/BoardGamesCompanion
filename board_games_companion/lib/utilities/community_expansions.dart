import '../extensions/string_extensions.dart';
import '../models/community/community_models.dart';
import '../models/hive/board_game_details.dart';

/// The expansions among the [games] of a community, by the id of their base game.
///
/// The members only share the base game of an expansion when they have linked it by hand. For the
/// others it comes from what this phone knows of BGG, or from the name.
Map<String, List<CommunityGame>> expansionsByBaseGame(
  Iterable<CommunityGame> games,
  Map<String, BoardGameDetails> boardGamesById,
) {
  final baseGames = games.where((game) => !game.isExpansion).toList();
  final expansions = <String, List<CommunityGame>>{};
  for (final expansion in games.where((game) => game.isExpansion)) {
    final baseGame = _baseGameOf(expansion, baseGames, boardGamesById);
    if (baseGame != null) {
      (expansions[baseGame.id] ??= []).add(expansion);
    }
  }
  return expansions;
}

CommunityGame? _baseGameOf(
  CommunityGame expansion,
  List<CommunityGame> baseGames,
  Map<String, BoardGameDetails> boardGamesById,
) {
  bool isLinked(Iterable<String> ids, Set<String> otherIds) => ids.any((id) =>
      boardGamesById[id]?.expansions.any((link) => otherIds.contains(link.id)) ?? false);

  for (final game in baseGames) {
    if (game.ids.any(expansion.baseGameIds.contains)) {
      return game;
    }
  }
  for (final game in baseGames) {
    // BGG has the link in both directions
    if (isLinked(game.ids, expansion.ids) || isLinked(expansion.ids, game.ids)) {
      return game;
    }
  }

  // "Abyss: Leviathan" belongs to "Abyss". Of several games the longest name is the closest
  final name = normalizeName(expansion.name);
  CommunityGame? closest;
  for (final game in baseGames) {
    final baseName = normalizeName(game.name);
    final isStart = baseName.isNotEmpty &&
        RegExp('^${RegExp.escape(baseName)}\\s*[:\u2013\u2014-]').hasMatch(name);
    if (isStart && baseName.length > (closest?.name.length ?? 0)) {
      closest = game;
    }
  }
  return closest;
}
