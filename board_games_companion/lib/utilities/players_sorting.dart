import '../common/app_text.dart';
import '../models/hive/player.dart';
import '../models/hive/playthrough.dart';

enum PlayersSort { name, mostPlayed, lastPlayed }

/// Players without any plays go to the bottom of the list, unless sorted by name.
List<Player> sortPlayers(
  List<Player> players,
  PlayersSort sort,
  Iterable<Playthrough> playthroughs,
) {
  int compareNames(Player player, Player otherPlayer) =>
      (player.name ?? '').toLowerCase().compareTo((otherPlayer.name ?? '').toLowerCase());
  if (sort == PlayersSort.name) {
    return [...players]..sort(compareNames);
  }

  final values = <String, int>{};
  for (final playthrough in playthroughs) {
    final startedAt = playthrough.startDate.millisecondsSinceEpoch;
    for (final playerId in playthrough.playerIds) {
      final value = values[playerId];
      values[playerId] = sort == PlayersSort.mostPlayed
          ? (value ?? 0) + 1
          : value == null || startedAt > value
              ? startedAt
              : value;
    }
  }

  return [...players]..sort((player, otherPlayer) {
      final value = values[player.id];
      final otherValue = values[otherPlayer.id];
      if (value == otherValue) {
        return compareNames(player, otherPlayer);
      }
      if (value == null || otherValue == null) {
        return value == null ? 1 : -1;
      }

      return otherValue.compareTo(value);
    });
}

String playersSortLabel(PlayersSort sort) => switch (sort) {
      PlayersSort.name => AppText.playerGamesSortByName,
      PlayersSort.mostPlayed => AppText.playersSortMostPlays,
      PlayersSort.lastPlayed => AppText.playersComparisonLastPlayed,
    };
