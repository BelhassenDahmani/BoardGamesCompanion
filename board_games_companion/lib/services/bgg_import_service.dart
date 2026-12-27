import 'package:collection/collection.dart';
import 'package:injectable/injectable.dart';
import 'package:uuid/uuid.dart';

import '../models/bgg/bgg_play_record.dart';
import '../models/hive/player.dart';
import '../models/player_score.dart';
import '../stores/board_games_store.dart';
import '../stores/players_store.dart';
import '../stores/playthroughs_store.dart';
import '../utilities/bgg_play_converter.dart';
import 'expansions_service.dart';

/// Adds plays from BGG to the history of the user.
@singleton
class BggImportService {
  BggImportService(
    this._playersStore,
    this._playthroughsStore,
    this._boardGamesStore,
    this._expansionsService,
  );

  final PlayersStore _playersStore;
  final PlaythroughsStore _playthroughsStore;
  final BoardGamesStore _boardGamesStore;
  final ExpansionsService _expansionsService;

  /// Returns the number of plays that couldn't be added.
  Future<int> addPlays(
    Player owner,
    List<BggPlayRecord> records, {
    void Function(int added)? onProgress,
  }) async {
    final recordsByGameId = groupBy(records, (BggPlayRecord record) => record.boardGameId);
    for (final entry in recordsByGameId.entries) {
      if (!_boardGamesStore.allBoardGamesMap.containsKey(entry.key)) {
        await _boardGamesStore.addOrUpdateBoardGame(boardGameFromRecords(entry.key, entry.value));
      }
    }

    var failed = 0;
    var added = 0;
    for (final record in records) {
      final recordPlayers = recordPlayersWithOwner(record, owner);
      final players = <Player>[];
      for (final recordPlayer in recordPlayers) {
        players.add(await _findOrCreatePlayer(recordPlayer, owner));
      }

      // The same person listed twice would end up with a single score
      final isValid = players.map((player) => player.id).toSet().length == players.length;
      // On BGG a play with an expansion is often logged on the expansion alone
      final baseGame = _expansionsService.baseGameOf(record.boardGameId);
      final boardGame = baseGame ?? _boardGamesStore.allBoardGamesMap[record.boardGameId]!;
      for (var i = 0; i < record.quantity; i++) {
        final scores = scoresFromRecord(
          players: recordPlayers,
          playerIds: players.map((player) => player.id).toList(),
          boardGame: boardGame,
          createId: () => const Uuid().v4(),
        );
        final playthrough = isValid
            ? await _playthroughsStore.createPlaythrough(
                boardGame.id,
                players,
                {
                  for (var index = 0; index < players.length; index++)
                    players[index].id: PlayerScore(player: players[index], score: scores[index]),
                },
                record.date,
                Duration(minutes: record.playtimeInMinutes ~/ record.quantity),
                bggPlayId: record.id,
              )
            : null;
        if (playthrough == null) {
          failed++;
        } else if (baseGame != null) {
          await _expansionsService.setExpansionIds(playthrough.id, {record.boardGameId});
        }
      }

      onProgress?.call(++added);
    }

    return failed;
  }

  Future<Player> _findOrCreatePlayer(BggRecordPlayer recordPlayer, Player owner) async {
    if (isSamePlayer(owner, recordPlayer)) {
      return owner;
    }

    final existingPlayer =
        _playersStore.players.firstWhereOrNull((player) => isSamePlayer(player, recordPlayer));
    if (existingPlayer != null) {
      return existingPlayer;
    }

    final player = Player(
      id: const Uuid().v4(),
      name: recordPlayer.name,
      bggName: recordPlayer.username,
    );
    await _playersStore.createOrUpdatePlayer(player);
    return player;
  }
}
