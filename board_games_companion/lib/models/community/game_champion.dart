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
    required this.best,
    required this.missingWins,
  });

  final String gameId;
  final String gameName;
  final String? imageUrl;

  /// How often it was played by anybody.
  final int plays;
  final GameChampion best;

  /// How many wins in a row [best] still needs for the crown.
  final int missingWins;

  bool get hasChampion => missingWins == 0;
}

/// The one to beat at a game: wins more often than anybody else in the community.
@immutable
class GameChampion {
  const GameChampion({required this.user, required this.gameName, required this.record});

  final CommunityUser user;
  final String gameName;
  final WinRecord record;
}
