import '../hive/player.dart';
import '../play_stats_filter.dart';

class PlayerPlaysPageArguments {
  const PlayerPlaysPageArguments({
    required this.player,
    this.opponent,
    this.filter = const PlayStatsFilter(),
  });

  final Player player;

  /// When set, only the plays that both players took part in are shown.
  final Player? opponent;
  final PlayStatsFilter filter;
}

class PlayerGamesPageArguments {
  const PlayerGamesPageArguments({required this.player});

  final Player player;
}

class PlayersRankingPageArguments {
  const PlayersRankingPageArguments({this.filter = const PlayStatsFilter()});

  final PlayStatsFilter filter;
}

class PlayersComparisonPageArguments {
  const PlayersComparisonPageArguments({
    this.player,
    this.opponent,
  });

  final Player? player;
  final Player? opponent;
}
