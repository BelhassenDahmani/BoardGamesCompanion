import 'package:flutter/foundation.dart';

import '../player_profile_statistics.dart';
import 'community_models.dart';

/// The one to beat at a game: wins more often than anybody else in the community.
@immutable
class GameChampion {
  const GameChampion({required this.user, required this.gameName, required this.record});

  final CommunityUser user;
  final String gameName;
  final WinRecord record;
}
