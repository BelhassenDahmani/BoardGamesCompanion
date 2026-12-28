import '../extensions/string_extensions.dart';
import '../models/community/community_models.dart';

/// How many can play, and the expansion that makes it possible, if any.
typedef SeatLimit = ({int seats, CommunityGame? expansion});

/// Null when nobody knows how many players the game is for.
///
/// An expansion counts when anybody in the community owns it.
SeatLimit? calculateSeatLimit(CommunityGame game, List<CommunityGame> games) {
  if (!game.hasMaxPlayers) {
    return null;
  }

  SeatLimit limit = (seats: game.maxPlayers!, expansion: null);
  for (final expansion in games) {
    if (expansion.isExpansion &&
        (expansion.maxPlayers ?? 0) > limit.seats &&
        _isExpansionOf(expansion, game, games)) {
      limit = (seats: expansion.maxPlayers!, expansion: expansion);
    }
  }

  return limit;
}

/// The game with this name, if anybody in the community owns it.
CommunityGame? findCommunityGame(String name, List<CommunityGame> games) {
  final searchedName = normalizeName(name);
  for (final game in games) {
    if (!game.isExpansion && normalizeName(game.name) == searchedName) {
      return game;
    }
  }

  return null;
}

/// What the owner of the expansion has picked wins over its name. Names on BGG start with the one
/// of the base game, and the longest one fits best: "Eclipse" is another game than "Eclipse:
/// Second Dawn for the Galaxy".
bool _isExpansionOf(CommunityGame expansion, CommunityGame game, List<CommunityGame> games) {
  if (expansion.baseGameIds.isNotEmpty) {
    return expansion.baseGameIds.intersection(game.ids).isNotEmpty;
  }

  if (!_startsWithName(expansion.name, game.name)) {
    return false;
  }

  return !games.any((otherGame) =>
      !otherGame.isExpansion &&
      otherGame.name.length > game.name.length &&
      _startsWithName(expansion.name, otherGame.name));
}

bool _startsWithName(String expansionName, String gameName) {
  final expansion = normalizeName(expansionName);
  final game = normalizeName(gameName);
  return expansion.length > game.length &&
      expansion.startsWith(game) &&
      !RegExp('[a-z0-9]').hasMatch(expansion[game.length]);
}
