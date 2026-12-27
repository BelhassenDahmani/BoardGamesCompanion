import 'package:clock/clock.dart';
import 'package:collection/collection.dart';
import 'package:injectable/injectable.dart';

import '../../models/hive/board_game_details.dart';
import '../../models/hive/player.dart';
import '../../models/hive/playthrough.dart';
import '../../models/hive/score.dart';
import '../../models/play_stats_filter.dart';
import '../../models/player_profile_statistics.dart';
import '../../stores/board_games_store.dart';
import '../../stores/players_store.dart';
import '../../stores/playthroughs_store.dart';
import '../../stores/scores_store.dart';
import '../../utilities/player_statistics_calculator.dart';

/// Shared by the pages that let the user explore the statistics of the players.
///
/// It has no state of its own, all methods read from the observable stores and need to be called
/// from within an Observer.
@injectable
class PlayerStatisticsViewModel {
  PlayerStatisticsViewModel(
    this._playersStore,
    this._playthroughsStore,
    this._scoresStore,
    this._boardGamesStore,
  );

  final PlayersStore _playersStore;
  final PlaythroughsStore _playthroughsStore;
  final ScoresStore _scoresStore;
  final BoardGamesStore _boardGamesStore;

  /// Every player that finished at least one game, including the deleted ones.
  List<Player> get playersWithPlays {
    final playerIds =
        _playthroughsStore.finishedPlaythroughs.expand((p) => p.playerIds).toSet();
    return _playersStore.players.where((player) => playerIds.contains(player.id)).toList()
      ..sort((player, otherPlayer) => _compareNames(player.name, otherPlayer.name));
  }

  List<BoardGameDetails> get playedGames {
    final boardGameIds =
        _playthroughsStore.finishedPlaythroughs.map((p) => p.boardGameId).toSet();
    return boardGameIds.map((id) => _boardGamesStore.allBoardGamesMap[id]).nonNulls.toList()
      ..sort((boardGame, otherBoardGame) => _compareNames(boardGame.name, otherBoardGame.name));
  }

  BoardGameDetails? boardGame(String? boardGameId) =>
      _boardGamesStore.allBoardGamesMap[boardGameId];

  PlayerProfileStatistics? statistics(
    Player player,
    PlayStatsFilter filter, {
    Player? opponent,
  }) =>
      _calculate(player, _playthroughs(filter, [player, if (opponent != null) opponent]));

  List<PlayerRanking> ranking(
    PlayStatsFilter filter,
    RankingMetric metric, {
    int minimumPlays = 1,
  }) {
    final playthroughs = _playthroughs(filter, const []);
    final statisticsByPlayer = <Player, PlayerProfileStatistics>{};
    for (final player in playersWithPlays) {
      final statistics = _calculate(player, playthroughs);
      if (statistics != null) {
        statisticsByPlayer[player] = statistics;
      }
    }

    return rankPlayers(
      statisticsByPlayer: statisticsByPlayer,
      metric: metric,
      minimumPlays: minimumPlays,
    );
  }

  /// Head-to-head records of [player] against [opponent] split by game, most played first.
  List<({BoardGameDetails boardGame, HeadToHeadRecord record})> headToHeadByGame(
    Player player,
    Player opponent,
    PlayStatsFilter filter,
  ) {
    final playthroughsByGameId = groupBy(
      _playthroughs(filter, [player, opponent]),
      (Playthrough playthrough) => playthrough.boardGameId,
    );
    final records = <({BoardGameDetails boardGame, HeadToHeadRecord record})>[];
    for (final entry in playthroughsByGameId.entries) {
      final boardGame = _boardGamesStore.allBoardGamesMap[entry.key];
      final record = _calculate(player, entry.value)
          ?.headToHeadRecords
          .firstWhereOrNull((record) => record.opponent.id == opponent.id);
      if (boardGame != null && record != null) {
        records.add((boardGame: boardGame, record: record));
      }
    }

    return records
      ..sort((entry, otherEntry) {
        final comparison = otherEntry.record.sharedPlays.compareTo(entry.record.sharedPlays);
        return comparison != 0
            ? comparison
            : _compareNames(entry.boardGame.name, otherEntry.boardGame.name);
      });
  }

  /// Most recent first.
  List<PlayerPlay> plays(Player player, PlayStatsFilter filter, {Player? opponent}) {
    final playthroughs = _playthroughs(filter, [player, if (opponent != null) opponent])
      ..sort((playthrough, otherPlaythrough) =>
          otherPlaythrough.startDate.compareTo(playthrough.startDate));
    final scoresByPlaythroughId =
        groupBy(_scoresStore.scores, (Score score) => score.playthroughId);
    final playersById = _playersStore.playersById;

    return playthroughs.map((playthrough) {
      final scores = scoresByPlaythroughId[playthrough.id] ?? <Score>[];
      final boardGame = _boardGamesStore.allBoardGamesMap[playthrough.boardGameId];
      return PlayerPlay(
        playthrough: playthrough,
        boardGame: boardGame,
        opponents: playthrough.playerIds
            .where((playerId) => playerId != player.id)
            .map((playerId) => playersById[playerId])
            .nonNulls
            .toList(),
        result: calculatePlayResult(player.id, scores, boardGame),
        score: isCoopGame(boardGame)
            ? null
            : scores.firstWhereOrNull((score) => score.playerId == player.id)?.scoreFormatted,
      );
    }).toList();
  }

  PlayerProfileStatistics? _calculate(Player player, List<Playthrough> playthroughs) =>
      calculatePlayerProfileStatistics(
        playerId: player.id,
        finishedPlaythroughs: playthroughs,
        scores: _scoresStore.scores,
        boardGamesById: _boardGamesStore.allBoardGamesMap,
        playersById: _playersStore.playersById,
        now: clock.now(),
      );

  List<Playthrough> _playthroughs(PlayStatsFilter filter, List<Player> players) {
    final now = clock.now();
    return _playthroughsStore.finishedPlaythroughs
        .where((playthrough) =>
            players.every((player) => playthrough.playerIds.contains(player.id)) &&
            filter.matches(
              playthrough,
              _boardGamesStore.allBoardGamesMap[playthrough.boardGameId],
              now,
            ))
        .toList();
  }

  int _compareNames(String? name, String? otherName) =>
      (name ?? '').toLowerCase().compareTo((otherName ?? '').toLowerCase());
}
