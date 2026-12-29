import '../../pages/player_statistics/player_statistics_view_model.dart';
import '../hive/player.dart';
import '../play_stats_filter.dart';

class PlayerPlaysPageArguments {
  const PlayerPlaysPageArguments({
    required this.player,
    this.opponent,
    this.filter = const PlayStatsFilter(),
    this.isElsewhere = false,
    this.source,
  });

  final Player player;

  /// When set, only the plays that both players took part in are shown.
  final Player? opponent;
  final PlayStatsFilter filter;

  /// Show the plays that the player logged on BGG without the user of the app.
  final bool isElsewhere;

  /// Where the plays come from, the ones on this phone when null.
  final PlayerStatisticsViewModel? source;
}

class PlayerGamesPageArguments {
  const PlayerGamesPageArguments({
    required this.player,
    this.opponent,
    this.isElsewhere = false,
    this.source,
    this.filter = const PlayStatsFilter(),
  });

  final Player player;
  final Player? opponent;
  final bool isElsewhere;

  /// Where the plays come from, the ones on this phone when null.
  final PlayerStatisticsViewModel? source;
  final PlayStatsFilter filter;
}

class PlayersRankingPageArguments {
  const PlayersRankingPageArguments({this.filter = const PlayStatsFilter()});

  final PlayStatsFilter filter;
}

class PlayersComparisonPageArguments {
  const PlayersComparisonPageArguments({
    this.player,
    this.opponent,
    this.filter = const PlayStatsFilter(),
  });

  final Player? player;
  final Player? opponent;
  final PlayStatsFilter filter;
}

class PlayersSharedGamesPageArguments {
  const PlayersSharedGamesPageArguments({
    required this.player,
    required this.opponent,
    required this.isTogether,
    required this.filter,
  });

  final Player player;
  final Player opponent;
  final bool isTogether;
  final PlayStatsFilter filter;
}

class BggImportPageArguments {
  const BggImportPageArguments({required this.player});

  final Player player;
}
