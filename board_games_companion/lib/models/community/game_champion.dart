import 'package:flutter/foundation.dart';

import '../player_profile_statistics.dart';
import 'community_models.dart';

/// A game with its champion, or with whoever is the closest to the crown.
@immutable
class GameStanding {
  const GameStanding({
    required this.gameId,
    required this.gameName,
    required this.imageUrl,
    required this.plays,
    required this.missingWins,
    this.best,
    this.previousChampion,
  });

  final String gameId;
  final String gameName;
  final String? imageUrl;

  /// How often it was played by anybody.
  final int plays;

  /// Null when nobody has played it in that year.
  final GameChampion? best;

  /// Of the year before.
  final GameChampion? previousChampion;

  /// How many wins in a row [best] still needs for the crown.
  final int missingWins;

  bool get hasChampion => missingWins == 0;
}

/// The one to beat at a game: wins more often than anybody else in the community.
@immutable
class GameChampion {
  const GameChampion({
    required this.user,
    required this.gameName,
    required this.record,
    this.year,
    this.gameId,
    this.imageUrl,
  });

  final CommunityUser user;
  final String gameName;
  final WinRecord record;

  /// Null for all of them.
  final int? year;
  final String? gameId;
  final String? imageUrl;
}
