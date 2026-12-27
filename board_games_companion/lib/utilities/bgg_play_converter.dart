import 'package:collection/collection.dart';

import '../common/enums/game_classification.dart';
import '../common/enums/game_family.dart';
import '../common/enums/playthrough_status.dart';
import '../models/bgg/bgg_play_record.dart';
import '../models/hive/board_game_details.dart';
import '../models/hive/board_game_settings.dart';
import '../models/hive/no_score_game_result.dart';
import '../models/hive/player.dart';
import '../models/hive/playthrough.dart';
import '../models/hive/score.dart';
import '../models/hive/score_game_results.dart';
import '../models/play_stats_filter.dart';

bool isSamePlayer(Player player, BggRecordPlayer recordPlayer) {
  final bggName = player.bggName?.trim().toLowerCase() ?? '';
  final username = recordPlayer.username?.toLowerCase() ?? '';
  if (bggName.isNotEmpty && username.isNotEmpty) {
    return bggName == username;
  }

  final name = player.name?.trim().toLowerCase() ?? '';
  return name.isNotEmpty && name == recordPlayer.name.toLowerCase();
}

/// People often log plays on BGG without adding any players, not even themselves.
List<BggRecordPlayer> recordPlayersWithOwner(BggPlayRecord record, Player owner) =>
    record.players.any((player) => isSamePlayer(owner, player))
        ? record.players
        : [
            BggRecordPlayer(name: owner.name ?? '', username: owner.bggName),
            ...record.players,
          ];

/// A game that isn't in the app yet.
///
/// BGG doesn't tell co-op plays apart, but only there everyone wins or loses together.
BoardGameDetails boardGameFromRecords(String boardGameId, Iterable<BggPlayRecord> records) {
  final sharedPlays = records.where((record) => record.players.length > 1);
  final isCoop = sharedPlays.any((record) => record.players.every((player) => player.isWinner)) &&
      sharedPlays.every((record) =>
          record.players.every((player) => player.isWinner) ||
          record.players.every((player) => !player.isWinner));
  return BoardGameDetails(
    id: boardGameId,
    name: records.first.boardGameName,
    settings: isCoop
        ? const BoardGameSettings(
            gameFamily: GameFamily.Cooperative,
            gameClassification: GameClassification.NoScore,
          )
        : null,
  );
}

/// Scores by the position of the player in [players].
///
/// The winners marked on BGG come first, everyone else is ordered by points.
List<Score> scoresFromRecord({
  required List<BggRecordPlayer> players,
  required List<String> playerIds,
  required BoardGameDetails boardGame,
  required String Function() createId,
  String? playthroughId,
}) {
  final hasWinner = players.any((player) => player.isWinner);
  final isCoop = isCoopGame(boardGame);
  final isLowestFirst = boardGame.settings?.gameFamily == GameFamily.LowestScore;

  int? placeOf(BggRecordPlayer player) {
    if (!hasWinner) {
      // Without a winner the points decide, if there are any
      return null;
    }

    if (player.isWinner) {
      return 1;
    }

    final playersAbove = players.where((otherPlayer) {
      if (otherPlayer.isWinner) {
        return true;
      }

      if (otherPlayer.score == null || player.score == null) {
        return otherPlayer.score != null && player.score == null;
      }

      return isLowestFirst
          ? otherPlayer.score! < player.score!
          : otherPlayer.score! > player.score!;
    });
    return playersAbove.length + 1;
  }

  return players
      .mapIndexed((index, player) => Score(
            id: createId(),
            playerId: playerIds[index],
            boardGameId: boardGame.id,
            playthroughId: playthroughId,
            scoreGameResult:
                isCoop ? null : ScoreGameResult(points: player.score, place: placeOf(player)),
            noScoreGameResult: isCoop
                ? NoScoreGameResult(
                    cooperativeGameResult:
                        hasWinner ? CooperativeGameResult.win : CooperativeGameResult.loss,
                  )
                : null,
          ))
      .toList();
}

/// Plays logged on BGG in the shape that the statistics are calculated from. Nothing is stored.
class ConvertedPlays {
  ConvertedPlays({
    required Player owner,
    required List<BggPlayRecord> records,
    required List<Player> knownPlayers,
    required Map<String, BoardGameDetails> knownBoardGames,
  }) {
    players.add(owner);
    final recordsByGameId = groupBy(records, (BggPlayRecord record) => record.boardGameId);
    for (final entry in recordsByGameId.entries) {
      boardGamesById[entry.key] =
          knownBoardGames[entry.key] ?? boardGameFromRecords(entry.key, entry.value);
    }

    for (final record in records) {
      final recordPlayers = recordPlayersWithOwner(record, owner);
      final playerIds =
          recordPlayers.map((player) => _findOrAdd(player, owner, knownPlayers).id).toList();
      for (var i = 0; i < record.quantity; i++) {
        final playthroughId = 'bgg-${record.id}-$i';
        var scoreIndex = 0;
        playthroughs.add(Playthrough(
          id: playthroughId,
          boardGameId: record.boardGameId,
          playerIds: playerIds,
          scoreIds: const [],
          startDate: record.date,
          endDate: record.date.add(Duration(minutes: record.playtimeInMinutes ~/ record.quantity)),
          status: PlaythroughStatus.Finished,
          bggPlayId: record.id,
        ));
        scores.addAll(scoresFromRecord(
          players: recordPlayers,
          playerIds: playerIds,
          boardGame: boardGamesById[record.boardGameId]!,
          playthroughId: playthroughId,
          createId: () => '$playthroughId-${scoreIndex++}',
        ));
      }
    }
  }

  final List<Player> players = [];
  final List<Playthrough> playthroughs = [];
  final List<Score> scores = [];
  final Map<String, BoardGameDetails> boardGamesById = {};

  Player _findOrAdd(BggRecordPlayer recordPlayer, Player owner, List<Player> knownPlayers) {
    if (isSamePlayer(owner, recordPlayer)) {
      return owner;
    }

    var player = players.firstWhereOrNull((player) => isSamePlayer(player, recordPlayer));
    if (player == null) {
      player = knownPlayers.firstWhereOrNull((player) => isSamePlayer(player, recordPlayer)) ??
          Player(
            id: 'bgg-${recordPlayer.username ?? recordPlayer.name}'.toLowerCase(),
            name: recordPlayer.name,
            bggName: recordPlayer.username,
          );
      players.add(player);
    }

    return player;
  }
}
