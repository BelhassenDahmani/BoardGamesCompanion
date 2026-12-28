import 'package:flutter/foundation.dart';

import 'api/search/board_game_search_dto.dart';

/// A game that was read from a photo.
@immutable
class ShelfTitle {
  const ShelfTitle({required this.name, this.isSure = true});

  final String name;

  /// Part of the box is hidden, or hard to read.
  final bool isSure;
}

/// A game from a photo that isn't in the collection.
@immutable
class ShelfMatch {
  const ShelfMatch({required this.title, required this.candidates, this.game});

  final ShelfTitle title;

  /// The games on BGG that it may be, the most likely one first.
  final List<BoardGameSearchResultDto> candidates;

  /// Null when BGG doesn't know it.
  final BoardGameSearchResultDto? game;

  String get name => game?.name ?? title.name;
}

@immutable
class ShelfComparison {
  const ShelfComparison({
    this.missing = const [],
    this.unknown = const [],
    this.ownedNames = const [],
    this.problem,
  });

  /// Known on BGG, but not in the collection.
  final List<ShelfMatch> missing;

  /// Neither in the collection nor found on BGG.
  final List<ShelfTitle> unknown;

  /// Names of the games that are already in the collection.
  final List<String> ownedNames;

  /// Why some games couldn't be looked up, to show to the user.
  final String? problem;
}
