import '../hive/board_game_details.dart';
import '../hive/player.dart';

/// Opens a game ready to log a play of the [players].
class PlayNowArguments {
  const PlayNowArguments({
    required this.boardGame,
    this.players = const [],
    this.expansionIds = const {},
  });

  static const String route = '/playNow';

  final BoardGameDetails boardGame;
  final List<Player> players;
  final Set<String> expansionIds;
}
