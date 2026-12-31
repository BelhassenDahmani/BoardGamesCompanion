import 'package:clock/clock.dart';
import 'package:collection/collection.dart';
import 'package:injectable/injectable.dart';

import '../../common/app_text.dart';
import '../../models/high_scores.dart';
import '../../models/hive/board_game_details.dart';
import '../../models/hive/player.dart';
import '../../models/hive/playthrough.dart';
import '../../models/hive/score.dart';
import '../../models/play_stats_filter.dart';
import '../../models/player_profile_statistics.dart';
import '../../models/player_score.dart';
import '../../models/playthroughs/playthrough_details.dart';
import '../../stores/board_games_store.dart';
import '../../stores/player_extras_store.dart';
import '../../stores/players_store.dart';
import '../../stores/playthroughs_store.dart';
import '../../stores/scores_store.dart';
import '../../utilities/bgg_play_converter.dart';
import '../../utilities/period_review_calculator.dart';
import '../../utilities/player_statistics_calculator.dart';
import '../../utilities/shared_plays_converter.dart';
import '../plays/board_game_playthrough.dart';

/// How often two players have played a game, together and in total.
///
/// The last time played is the one of the plays together, if there are any.
typedef SharedGame = ({
  BoardGameDetails boardGame,
  int playsTogether,
  int playerPlays,
  int opponentPlays,
  HeadToHeadRecord? record,
  DateTime? lastTimePlayed,
});

/// A game with all of its plays, whoever took part.
typedef PlayedGame = ({
  BoardGameDetails boardGame,
  int plays,
  int playtimeInSeconds,
  DateTime lastTimePlayed,
});

/// How somebody did in a play. They have no name when they aren't in the community.
typedef PlayScore = ({Player? player, PlayResult? result, String? points, bool isFirst});

/// Where the statistics are calculated from.
abstract class _PlaysSource {
  Iterable<Player> get players;
  List<Playthrough> get finishedPlaythroughs;
  Iterable<Score> get scores;
  Map<String, BoardGameDetails> get boardGamesById;
  Map<String, Player> get playersById;
  Map<String, String> get firstPlayerIds;
}

/// Plays recorded in the app.
class _StoresSource implements _PlaysSource {
  _StoresSource(
    this._playersStore,
    this._playthroughsStore,
    this._scoresStore,
    this._boardGamesStore,
    this._extrasStore,
  );

  final PlayersStore _playersStore;
  final PlaythroughsStore _playthroughsStore;
  final ScoresStore _scoresStore;
  final BoardGamesStore _boardGamesStore;
  final PlayerExtrasStore _extrasStore;

  @override
  Iterable<Player> get players => _playersStore.players;

  @override
  List<Playthrough> get finishedPlaythroughs => _playthroughsStore.finishedPlaythroughs;

  @override
  Iterable<Score> get scores => _scoresStore.scores;

  @override
  Map<String, BoardGameDetails> get boardGamesById => _boardGamesStore.allBoardGamesMap;

  @override
  Map<String, Player> get playersById => _playersStore.playersById;

  @override
  Map<String, String> get firstPlayerIds => _extrasStore.firstPlayerIds;
}

/// Plays that a friend logged on BGG without the user of the app.
class _ElsewhereSource implements _PlaysSource {
  _ElsewhereSource(this._plays);

  final ConvertedPlays _plays;

  @override
  Iterable<Player> get players => _plays.players;

  @override
  List<Playthrough> get finishedPlaythroughs => _plays.playthroughs;

  @override
  Iterable<Score> get scores => _plays.scores;

  @override
  Map<String, BoardGameDetails> get boardGamesById => _plays.boardGamesById;

  @override
  late final Map<String, Player> playersById = {
    for (final player in _plays.players) player.id: player,
  };

  @override
  Map<String, String> get firstPlayerIds => const {};
}

/// Plays that the members of a community have shared, with the members as players.
class _SharedSource implements _PlaysSource {
  _SharedSource(this._plays);

  final ConvertedSharedPlays _plays;

  @override
  Iterable<Player> get players => _plays.members;

  @override
  List<Playthrough> get finishedPlaythroughs => _plays.playthroughs;

  @override
  Iterable<Score> get scores => _plays.scores;

  @override
  Map<String, BoardGameDetails> get boardGamesById => _plays.boardGamesById;

  @override
  Map<String, Player> get playersById => _plays.playersById;

  @override
  Map<String, String> get firstPlayerIds => _plays.firstPlayerIds;
}

/// Shared by the pages that let the user explore the statistics of the players.
///
/// It has no state of its own, all methods read from the observable stores and need to be called
/// from within an Observer.
@injectable
class PlayerStatisticsViewModel {
  PlayerStatisticsViewModel(
    PlayersStore playersStore,
    PlaythroughsStore playthroughsStore,
    ScoresStore scoresStore,
    BoardGamesStore boardGamesStore,
    PlayerExtrasStore extrasStore,
  )   : _extrasStore = extrasStore,
        isElsewhere = false,
        _source = _StoresSource(
          playersStore,
          playthroughsStore,
          scoresStore,
          boardGamesStore,
          extrasStore,
        );

  PlayerStatisticsViewModel._elsewhere(this._extrasStore, this._source) : isElsewhere = true;

  /// Statistics of the plays that the members of a community have shared.
  PlayerStatisticsViewModel.shared(ConvertedSharedPlays plays)
      : _extrasStore = null,
        _source = _SharedSource(plays),
        isElsewhere = true;

  /// Whose phone the play comes from, only known for shared plays.
  String? recorderIdOf(String playId) => switch (_source) {
        final _SharedSource source => source._plays.recorderIdOf(playId),
        _ => null,
      };

  /// The id of a shared play on the phone of the user. Null when only others have recorded it.
  String? recordedPlayId(String playId, String? userId) => switch (_source) {
        final _SharedSource source when userId != null =>
          source._plays.recordedPlayId(playId, userId),
        _ => null,
      };

  /// Null for shared plays, the extras are about the ones on this phone.
  final PlayerExtrasStore? _extrasStore;
  final _PlaysSource _source;

  /// Plays from elsewhere aren't stored in the history of the user and can't be opened.
  final bool isElsewhere;

  /// The player that is the user of the app, if known.
  Player? get me => _source.playersById[_extrasStore?.myPlayerId];

  Player? player(String id) => _source.playersById[id];

  bool hasElsewherePlays(Player player) =>
      _extrasStore?.elsewherePlays(player.id).isNotEmpty ?? false;

  /// Statistics of the plays that [player] logged on BGG without the user of the app.
  PlayerStatisticsViewModel elsewhere(Player player) => PlayerStatisticsViewModel._elsewhere(
        _extrasStore,
        _ElsewhereSource(ConvertedPlays(
          owner: player,
          records: _extrasStore?.elsewherePlays(player.id) ?? const [],
          knownPlayers: _source.players.toList(),
          knownBoardGames: _source.boardGamesById,
        )),
      );

  /// Every player that finished at least one game, including the deleted ones.
  List<Player> get playersWithPlays {
    final playerIds =
        _source.finishedPlaythroughs.expand((p) => p.playerIds).toSet();
    return _source.players.where((player) => playerIds.contains(player.id)).toList()
      ..sort((player, otherPlayer) => _compareNames(player.name, otherPlayer.name));
  }

  List<BoardGameDetails> get playedGames {
    final boardGameIds =
        _source.finishedPlaythroughs.map((p) => p.boardGameId).toSet();
    return boardGameIds.map((id) => _source.boardGamesById[id]).nonNulls.toList()
      ..sort((boardGame, otherBoardGame) => _compareNames(boardGame.name, otherBoardGame.name));
  }

  /// Year of the first recorded play.
  int? get firstYear =>
      _source.finishedPlaythroughs.map((playthrough) => playthrough.startDate.year).minOrNull;

  /// The plays of everybody.
  List<Playthrough> everyPlay(PlayStatsFilter filter) => _playthroughs(filter, const []);

  /// Every game that anybody has played.
  List<PlayedGame> gamesOfEveryone(PlayStatsFilter filter) => [
        for (final plays in groupBy(
          _playthroughs(filter, const []),
          (Playthrough playthrough) => playthrough.boardGameId,
        ).entries)
          if (_source.boardGamesById[plays.key] case final boardGame?)
            (
              boardGame: boardGame,
              plays: plays.value.length,
              playtimeInSeconds: plays.value
                  .map((play) =>
                      (play.endDate ?? play.startDate).difference(play.startDate).inSeconds)
                  .sum,
              lastTimePlayed: plays.value.map((play) => play.startDate).max,
            ),
      ];

  BoardGameDetails? boardGame(String? boardGameId) =>
      _source.boardGamesById[boardGameId];

  /// Sums up the plays of [player], or of everyone when there is none.
  PeriodReview? review(Player? player, PlayStatsFilter filter) => calculatePeriodReview(
        playerId: player?.id,
        playthroughs: _playthroughs(filter, const []),
        allPlaythroughs: _source.finishedPlaythroughs,
        scores: _source.scores,
        boardGamesById: _source.boardGamesById,
        playersById: _source.playersById,
      );

  /// Names of the expansions used in a play.
  List<String> expansionNames(String playthroughId) => switch (_source) {
        final _SharedSource source => source._plays.expansionNames[playthroughId] ?? const [],
        _ => _expansionNamesOnThisPhone(playthroughId),
      };

  /// Shared plays have notes and expansions as well, the ones from BGG don't.
  bool get hasNotesAndExpansions => _source is! _ElsewhereSource;

  List<String> _expansionNamesOnThisPhone(String playthroughId) =>
      _extrasStore?.expansionNames(playthroughId, _source.boardGamesById) ?? const [];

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
      final boardGame = _source.boardGamesById[entry.key];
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

  /// Games that any of the two players has played and the owned ones that none of them has.
  ///
  /// Sorted by the number of plays together, then by the number of plays in total.
  List<SharedGame> sharedGames(Player player, Player opponent, PlayStatsFilter filter) {
    final playsByGameId = groupBy(
      _playthroughs(filter, const []).where((playthrough) =>
          playthrough.playerIds.contains(player.id) ||
          playthrough.playerIds.contains(opponent.id)),
      (Playthrough playthrough) => playthrough.boardGameId,
    );

    final recordsByGameId = {
      for (final entry in headToHeadByGame(player, opponent, filter))
        entry.boardGame.id: entry.record,
    };

    final games = <SharedGame>[];
    for (final boardGame in _source.boardGamesById.values) {
      final plays = playsByGameId[boardGame.id] ?? const <Playthrough>[];
      if (plays.isEmpty && !(_isOwnedBaseGame(boardGame) && _matchesGame(boardGame, filter))) {
        continue;
      }

      final playerPlays = plays.where((play) => play.playerIds.contains(player.id)).toList();
      final playsTogether =
          playerPlays.where((play) => play.playerIds.contains(opponent.id)).toList();
      games.add((
        boardGame: boardGame,
        playsTogether: playsTogether.length,
        playerPlays: playerPlays.length,
        opponentPlays: plays.where((play) => play.playerIds.contains(opponent.id)).length,
        record: recordsByGameId[boardGame.id],
        lastTimePlayed: (playsTogether.isEmpty ? plays : playsTogether)
            .map((play) => play.startDate)
            .maxOrNull,
      ));
    }

    return games
      ..sort((game, otherGame) {
        var comparison = otherGame.playsTogether.compareTo(game.playsTogether);
        if (comparison == 0) {
          comparison = (otherGame.playerPlays + otherGame.opponentPlays)
              .compareTo(game.playerPlays + game.opponentPlays);
        }

        return comparison != 0
            ? comparison
            : _compareNames(game.boardGame.name, otherGame.boardGame.name);
      });
  }

  /// Expansions are played with their base games, so they are never missing on their own.
  bool _isOwnedBaseGame(BoardGameDetails boardGame) =>
      (boardGame.isOwned ?? false) &&
      !(boardGame.isExpansion ?? false) &&
      (_extrasStore?.baseGameIds[boardGame.id] ?? '').isEmpty;

  bool _matchesGame(BoardGameDetails boardGame, PlayStatsFilter filter) =>
      (filter.boardGameId == null || filter.boardGameId == boardGame.id) &&
      (filter.playType == PlayType.all ||
          (filter.playType == PlayType.coop) == isCoopGame(boardGame));

  /// Every game with points. Co-op games have none, and like in the rankings of a community only
  /// its members count.
  List<GameHighScores> highScores(PlayStatsFilter filter) {
    final playersById = {for (final player in _source.players) player.id: player};
    final scoresByPlaythroughId =
        groupBy(_source.scores, (Score score) => score.playthroughId);
    final games = <GameHighScores>[];
    for (final MapEntry(key: gameId, value: playthroughs) in groupBy(
      _playthroughs(filter, const []),
      (Playthrough playthrough) => playthrough.boardGameId,
    ).entries) {
      final boardGame = _source.boardGamesById[gameId];
      if (boardGame == null || isCoopGame(boardGame)) {
        continue;
      }

      final scores = [
        for (final playthrough in playthroughs)
          for (final score in scoresByPlaythroughId[playthrough.id] ?? const <Score>[])
            if ((playersById[score.playerId], score.score) case (final player?, final points?)
                when playthrough.playerIds.contains(player.id))
              HighScore(player: player, playthrough: playthrough, points: points),
      ];
      if (scores.isNotEmpty) {
        games.add(GameHighScores(
          boardGame: boardGame,
          numberOfPlays: playthroughs.length,
          scores: scores,
        ));
      }
    }

    return games;
  }

  /// Most recent first.
  List<PlayerPlay> plays(Player player, PlayStatsFilter filter, {Player? opponent}) {
    final playthroughs = _playthroughs(filter, [player, if (opponent != null) opponent])
      ..sort((playthrough, otherPlaythrough) =>
          otherPlaythrough.startDate.compareTo(playthrough.startDate));
    final scoresByPlaythroughId =
        groupBy(_source.scores, (Score score) => score.playthroughId);
    final playersById = _source.playersById;

    return playthroughs.map((playthrough) {
      final scores = scoresByPlaythroughId[playthrough.id] ?? <Score>[];
      final boardGame = _source.boardGamesById[playthrough.boardGameId];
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

  /// The [plays] with everybody's scores, to search through them.
  List<BoardGamePlaythrough> withScores(List<PlayerPlay> plays) {
    final scoresByPlaythroughId =
        groupBy(_source.scores, (Score score) => score.playthroughId);
    final playersById = _source.playersById;
    return [
      for (final PlayerPlay(:playthrough, :boardGame) in plays)
        BoardGamePlaythrough(
          playthrough: PlaythroughDetails(
            playthrough: playthrough,
            playerScores: [
              for (final score in scoresByPlaythroughId[playthrough.id] ?? <Score>[])
                PlayerScore(player: playersById[score.playerId], score: score),
            ],
          ),
          boardGameDetails: boardGame ??
              BoardGameDetails(
                id: playthrough.boardGameId,
                name: AppText.playerPlaysRemovedGame,
              ),
        ),
    ];
  }

  /// Everybody who took part, the best first.
  List<PlayScore> scoresOf(PlayerPlay play) {
    final playthroughId = play.playthrough.id;
    final scores =
        _source.scores.where((score) => score.playthroughId == playthroughId).toList();
    final playersById = _source.playersById;
    return play.playthrough.playerIds
        .map((playerId) => (
              player: playersById[playerId],
              result: calculatePlayResult(playerId, scores, play.boardGame),
              points: scores
                  .firstWhereOrNull((score) => score.playerId == playerId)
                  ?.scoreFormatted,
              isFirst: _source.firstPlayerIds[playthroughId] == playerId,
            ))
        .sortedBy<num>((score) => score.result?.place ?? play.playthrough.playerIds.length + 1);
  }

  PlayerProfileStatistics? _calculate(Player player, List<Playthrough> playthroughs) =>
      calculatePlayerProfileStatistics(
        playerId: player.id,
        finishedPlaythroughs: playthroughs,
        scores: _source.scores,
        boardGamesById: _source.boardGamesById,
        playersById: _source.playersById,
        firstPlayerIds: _source.firstPlayerIds,
        now: clock.now(),
      );

  List<Playthrough> _playthroughs(PlayStatsFilter filter, List<Player> players) {
    final now = clock.now();
    return _source.finishedPlaythroughs
        .where((playthrough) =>
            players.every((player) => playthrough.playerIds.contains(player.id)) &&
            filter.matches(
              playthrough,
              _source.boardGamesById[playthrough.boardGameId],
              now,
            ))
        .toList();
  }

  int _compareNames(String? name, String? otherName) =>
      (name ?? '').toLowerCase().compareTo((otherName ?? '').toLowerCase());
}
