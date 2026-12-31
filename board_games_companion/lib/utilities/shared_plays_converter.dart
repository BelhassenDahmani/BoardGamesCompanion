import 'package:collection/collection.dart';

import '../common/enums/game_classification.dart';
import '../common/enums/game_family.dart';
import '../common/enums/playthrough_status.dart';
import '../models/community/community_models.dart';
import '../models/community/shared_play.dart';
import '../models/hive/board_game_details.dart';
import '../models/hive/board_game_settings.dart';
import '../models/hive/no_score_game_result.dart';
import '../models/hive/player.dart';
import '../models/hive/playthrough.dart';
import '../models/hive/score.dart';
import '../models/hive/score_game_results.dart';
import '../models/play_stats_filter.dart';
import '../stores/community_store.dart';

/// The plays of this phone that another member took part in, or all of the ones with the user when
/// [isEverything], as they are sent to the server.
///
/// Nobody else is named: whoever isn't in [userIdsByPlayerId] is only sent as a score.
List<Json> createSharedPlays({
  required String myUserId,
  required Map<String, String> userIdsByPlayerId,
  required Iterable<Playthrough> playthroughs,
  required Iterable<Score> scores,
  required Map<String, BoardGameDetails> boardGamesById,
  required Map<String, String> firstPlayerIds,
  bool isEverything = false,
}) {
  final scoresByPlaythroughId = groupBy(scores, (Score score) => score.playthroughId);
  return [
    for (final playthrough in playthroughs)
      if (boardGamesById[playthrough.boardGameId] != null &&
          playthrough.playerIds.any((id) =>
              (userIdsByPlayerId[id] ?? myUserId) != myUserId ||
              (isEverything && userIdsByPlayerId[id] == myUserId)))
        _createSharedPlay(
          playthrough,
          boardGamesById[playthrough.boardGameId]!,
          scoresByPlaythroughId[playthrough.id] ?? const [],
          userIdsByPlayerId,
          firstPlayerIds[playthrough.id],
        ),
  ];
}

Json _createSharedPlay(
  Playthrough playthrough,
  BoardGameDetails boardGame,
  List<Score> scores,
  Map<String, String> userIdsByPlayerId,
  String? firstPlayerId,
) {
  final isCoop = isCoopGame(boardGame);
  Json playerOf(String playerId) {
    final score = scores.firstWhereOrNull((score) => score.playerId == playerId);
    final coopResult = score?.noScoreGameResult?.cooperativeGameResult;
    final json = <String, dynamic>{
      'user_id': userIdsByPlayerId[playerId],
      'points': isCoop ? null : score?.score,
      'place': isCoop ? null : score?.scoreGameResult?.place,
      'tie': isCoop ? null : score?.scoreGameResult?.tiebreakerType?.name,
      'win': coopResult == null ? null : coopResult == CooperativeGameResult.win,
      'first': firstPlayerId == playerId ? true : null,
    };
    return json..removeWhere((_, value) => value == null);
  }

  return {
    'play_id': playthrough.id,
    'game_id': boardGame.id,
    'game_name': boardGame.name,
    'image_url': bggPhotoOrNull(boardGame.thumbnailUrl),
    'is_coop': isCoop,
    'is_lowest': boardGame.settings?.gameFamily == GameFamily.LowestScore,
    'played_at': playthrough.startDate.toUtc().toIso8601String(),
    'seconds':
        playthrough.endDate?.difference(playthrough.startDate).inSeconds.clamp(0, 1 << 30) ?? 0,
    'players': playthrough.playerIds.map(playerOf).toList(),
  };
}

/// Everybody at the table may have recorded the same evening on their own phone.
///
/// Plays are the same with the same game, day and results. When one phone has several of them
/// they really happened, so the phone with most of them counts.
List<SharedPlay> withoutDuplicates(Iterable<SharedPlay> plays) {
  // The same play comes once per community, and each may hide other players
  final playsById = <String, SharedPlay>{};
  for (final play in plays) {
    final knownPlay = playsById[play.id];
    if (knownPlay == null || knownPlay.numberOfMembers < play.numberOfMembers) {
      playsById[play.id] = play;
    }
  }

  return [
    for (final samePlays in groupBy(playsById.values, _keyOf).values)
      ...groupBy(samePlays, (SharedPlay play) => play.recorderId)
          .values
          .reduce((plays, otherPlays) => otherPlays.length > plays.length ? otherPlays : plays),
  ];
}

String _keyOf(SharedPlay play) {
  final results = [
    for (final player in play.players)
      '${player.user?.id ?? ''}:${player.points ?? ''}:${player.isWinner ?? ''}',
  ]..sort();
  final day = play.playedAt;
  return [_gameKeyOf(play), day.year, day.month, day.day, ...results].join('|');
}

/// Games created by hand have another id on every phone.
String _gameKeyOf(SharedPlay play) => play.gameName.trim().toLowerCase();

/// Shared plays in the shape that the statistics are calculated from. Nothing is stored.
class ConvertedSharedPlays {
  ConvertedSharedPlays(Iterable<SharedPlay> plays) : _plays = plays.toList() {
    final gameIds = <String, String>{};
    final uniquePlays = withoutDuplicates(plays);
    for (final MapEntry(key: name, value: plays) in groupBy(uniquePlays, _gameKeyOf).entries) {
      // The phones may disagree, and the order of the plays isn't the same everywhere
      final lowest = plays.where((play) => play.isLowest).length;
      _isLowestByName[name] = lowest * 2 > plays.length;
    }
    for (final play in uniquePlays) {
      final gameId = gameIds.putIfAbsent(_gameKeyOf(play), () => play.gameId);
      boardGamesById.putIfAbsent(gameId, () => _createBoardGame(gameId, play));
      _add(play, gameId);
    }
  }

  /// With the duplicates.
  final List<SharedPlay> _plays;
  final Map<String, bool> _isLowestByName = {};
  final Map<String, Player> playersById = {};
  final List<Playthrough> playthroughs = [];
  final List<Score> scores = [];
  final Map<String, BoardGameDetails> boardGamesById = {};
  final Map<String, String> firstPlayerIds = {};

  SharedPlay? _playOf(String id) => _plays.firstWhereOrNull((play) => play.id == id);

  String? recorderIdOf(String id) => _playOf(id)?.recorderId;

  /// The id that the play has on the phone of the user, who may have recorded it as well.
  String? recordedPlayId(String id, String userId) {
    final play = _playOf(id);
    if (play == null || play.recorderId == userId) {
      return play?.playId;
    }

    final key = _keyOf(play);
    return _plays
        .firstWhereOrNull((other) => other.recorderId == userId && _keyOf(other) == key)
        ?.playId;
  }

  void _add(SharedPlay play, String gameId) {
    final playerIds = <String>[];
    for (final (index, player) in play.players.indexed) {
      final user = player.user;
      // The ones without a name still count as opponents
      final playerId = user?.id ?? '${play.id}-$index';
      if (user != null) {
        playersById.putIfAbsent(playerId, () => Player(id: playerId, name: user.name));
      }
      if (player.isFirst) {
        firstPlayerIds[play.id] = playerId;
      }
      playerIds.add(playerId);
      scores.add(Score(
        id: '${play.id}-$index',
        playerId: playerId,
        boardGameId: gameId,
        playthroughId: play.id,
        scoreGameResult: play.isCoop
            ? null
            : ScoreGameResult(
                points: player.points,
                place: player.place,
                tiebreakerType: ScoreTiebreakerType.values.asNameMap()[player.tie],
              ),
        noScoreGameResult: player.isWinner == null
            ? null
            : NoScoreGameResult(
                cooperativeGameResult:
                    player.isWinner! ? CooperativeGameResult.win : CooperativeGameResult.loss,
              ),
      ));
    }
    playthroughs.add(Playthrough(
      id: play.id,
      boardGameId: gameId,
      playerIds: playerIds,
      scoreIds: const [],
      startDate: play.playedAt,
      endDate: play.playedAt.add(play.duration),
      status: PlaythroughStatus.Finished,
    ));
  }

  BoardGameDetails _createBoardGame(String gameId, SharedPlay play) => BoardGameDetails(
        id: gameId,
        name: play.gameName,
        thumbnailUrl: play.imageUrl,
        settings: play.isCoop
            ? const BoardGameSettings(
                gameFamily: GameFamily.Cooperative,
                gameClassification: GameClassification.NoScore,
              )
            : BoardGameSettings(
                gameFamily: _isLowestByName[_gameKeyOf(play)]!
                    ? GameFamily.LowestScore
                    : GameFamily.HighestScore,
              ),
      );
}
