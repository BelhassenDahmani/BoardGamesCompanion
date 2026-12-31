import 'package:collection/collection.dart';
import 'package:flutter/widgets.dart' show StringCharacters;

import '../common/enums/game_classification.dart';
import '../common/enums/game_family.dart';
import '../common/enums/playthrough_status.dart';
import '../extensions/string_extensions.dart';
import '../models/community/community_models.dart';
import '../models/community/shared_play.dart';
import '../models/hive/board_game_details.dart';
import '../models/hive/board_game_settings.dart';
import '../models/hive/no_score_game_result.dart';
import '../models/hive/player.dart';
import '../models/hive/playthrough.dart';
import '../models/hive/playthrough_note.dart';
import '../models/hive/score.dart';
import '../models/hive/score_game_results.dart';
import '../models/play_stats_filter.dart';
import '../stores/community_store.dart';

/// The plays of this phone that another member took part in, or all of the ones with the user when
/// [isEverything], as they are sent to the server.
///
/// The [importedIds] came from another member, who shares them already.
///
/// The server only shows the names in [namesByPlayerId] for players who aren't members.
List<Json> createSharedPlays({
  required String myUserId,
  required Map<String, String> userIdsByPlayerId,
  required Iterable<Playthrough> playthroughs,
  required Iterable<Score> scores,
  required Map<String, BoardGameDetails> boardGamesById,
  required Map<String, String> firstPlayerIds,
  bool isEverything = false,
  Set<String> importedIds = const {},
  Map<String, String> namesByPlayerId = const {},
  Map<String, List<String>> expansionIds = const {},
}) {
  final scoresByPlaythroughId = groupBy(scores, (Score score) => score.playthroughId);
  return [
    for (final playthrough in playthroughs)
      if (!importedIds.contains(playthrough.id) &&
          boardGamesById[playthrough.boardGameId] != null &&
          playthrough.playerIds.any((id) =>
              (userIdsByPlayerId[id] ?? myUserId) != myUserId ||
              (isEverything && userIdsByPlayerId[id] == myUserId)))
        _createSharedPlay(
          playthrough,
          boardGamesById[playthrough.boardGameId]!,
          scoresByPlaythroughId[playthrough.id] ?? const [],
          userIdsByPlayerId,
          firstPlayerIds[playthrough.id],
          namesByPlayerId,
          [
            for (final id in expansionIds[playthrough.id] ?? const <String>[])
              if (boardGamesById[id] case final expansion?) expansion,
          ],
        ),
  ];
}

const int _maxNumberOfNotes = 20;
const int _maxNoteLength = 1000;
const int _maxNameLength = 60;

String _shorten(String text, int length) =>
    text.length <= length ? text : text.characters.take(length).toString();

Json _createSharedPlay(
  Playthrough playthrough,
  BoardGameDetails boardGame,
  List<Score> scores,
  Map<String, String> userIdsByPlayerId,
  String? firstPlayerId,
  Map<String, String> namesByPlayerId,
  List<BoardGameDetails> expansions,
) {
  final isCoop = isCoopGame(boardGame);
  Json playerOf(String playerId) {
    final score = scores.firstWhereOrNull((score) => score.playerId == playerId);
    final coopResult = score?.noScoreGameResult?.cooperativeGameResult;
    final json = <String, dynamic>{
      'user_id': userIdsByPlayerId[playerId],
      'name': switch (namesByPlayerId[playerId]?.trim()) {
        null || '' => null,
        final name => _shorten(name, _maxNameLength),
      },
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
    'notes': [
      for (final note in (playthrough.notes ?? const <PlaythroughNote>[]).take(_maxNumberOfNotes))
        {
          'id': note.id,
          'text': _shorten(note.text, _maxNoteLength),
          'at': note.createdAt.toUtc().toIso8601String(),
        },
    ],
    'expansions': [
      for (final expansion in expansions) {'id': expansion.id, 'text': expansion.name},
    ],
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
    for (final samePlays in groupBy(playsById.values, sharedPlayKeyOf).values)
      ...groupBy(samePlays, (SharedPlay play) => play.recorderId)
          .values
          .reduce((plays, otherPlays) {
        final difference = otherPlays.length - plays.length;
        // The user knows the players by the names on their own phone
        final isMine = otherPlays.first.recorderId == myCommunityUserId();
        return difference > 0 || (difference == 0 && isMine) ? otherPlays : plays;
      }),
  ];
}

/// Set by the store of the shared plays.
String? Function() myCommunityUserId = () => null;

/// Changes whenever the recorder corrects the play. Starts with the game.
String sharedPlayVersionOf(SharedPlay play) => [
      _gameKeyOf(play),
      play.playedAt.toUtc().toIso8601String(),
      play.duration.inSeconds,
      for (final player in play.players)
        [
          player.user?.id ?? player.guestName,
          player.points,
          player.place,
          player.tie,
          player.isWinner,
          player.isFirst,
        ].join(','),
      for (final detail in [...?play.notes, ...?play.expansions]) '${detail.id} ${detail.text}',
    ].join('|');

/// Whether the two versions are about the same game.
bool isSameGame(String version, SharedPlay play) => version.startsWith('${_gameKeyOf(play)}|');

/// Notes keep where they come from, so that the ones of the user aren't replaced by a correction.
const String _sharedNotePrefix = 'shared-';

bool isSharedNote(PlaythroughNote note) => note.id.startsWith(_sharedNotePrefix);

List<PlaythroughNote> notesFromSharedPlay(SharedPlay play) => [
      for (final note in play.notes ?? const <SharedPlayDetail>[])
        PlaythroughNote(
          id: '$_sharedNotePrefix${note.id}',
          text: note.text,
          createdAt: note.createdAt ?? play.playedAt,
        ),
    ];

/// Players without an account are the same one when they have the same name.
const String _guestPrefix = 'guest-';

/// The same for a play that several people have recorded.
String sharedPlayKeyOf(SharedPlay play) {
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
  final Map<String, List<String>> expansionNames = {};

  /// Without the ones who aren't in the community.
  Iterable<Player> get members =>
      playersById.values.where((player) => !player.id.startsWith(_guestPrefix));

  SharedPlay? _playOf(String id) => _plays.firstWhereOrNull((play) => play.id == id);

  String? recorderIdOf(String id) => _playOf(id)?.recorderId;

  /// The id that the play has on the phone of the user, who may have recorded it as well.
  String? recordedPlayId(String id, String userId) {
    final play = _playOf(id);
    if (play == null || play.recorderId == userId) {
      return play?.playId;
    }

    final key = sharedPlayKeyOf(play);
    return _plays
        .firstWhereOrNull((other) => other.recorderId == userId && sharedPlayKeyOf(other) == key)
        ?.playId;
  }

  void _add(SharedPlay play, String gameId) {
    final playerIds = <String>[];
    for (final (index, player) in play.players.indexed) {
      final user = player.user;
      final guestId = '$_guestPrefix${normalizeName(player.guestName ?? '')}';
      final hasName = player.guestName != null && !playerIds.contains(guestId);
      // The ones without a name still count as opponents
      final playerId = user?.id ?? (hasName ? guestId : '${play.id}-$index');
      final name = user?.name ?? player.guestName;
      if (name != null) {
        playersById.putIfAbsent(playerId, () => Player(id: playerId, name: name));
      }
      if (player.isFirst) {
        firstPlayerIds[play.id] = playerId;
      }
      playerIds.add(playerId);
      scores.add(scoreFromSharedPlay(
        player,
        id: '${play.id}-$index',
        playerId: playerId,
        boardGameId: gameId,
        playthroughId: play.id,
        isCoop: play.isCoop,
      ));
    }
    final expansions = play.expansions ?? const [];
    if (expansions.isNotEmpty) {
      expansionNames[play.id] = expansions.map((expansion) => expansion.text).toList();
    }
    playthroughs.add(Playthrough(
      id: play.id,
      boardGameId: gameId,
      playerIds: playerIds,
      scoreIds: const [],
      startDate: play.playedAt,
      endDate: play.playedAt.add(play.duration),
      status: PlaythroughStatus.Finished,
      notes: notesFromSharedPlay(play),
    ));
  }

  BoardGameDetails _createBoardGame(String gameId, SharedPlay play) =>
      boardGameFromSharedPlay(play, id: gameId, isLowest: _isLowestByName[_gameKeyOf(play)]);
}

/// All that is known about a game from a [play] of it.
BoardGameDetails boardGameFromSharedPlay(SharedPlay play, {String? id, bool? isLowest}) =>
    BoardGameDetails(
      id: id ?? play.gameId,
      name: play.gameName,
      thumbnailUrl: play.imageUrl,
      settings: play.isCoop
          ? const BoardGameSettings(
              gameFamily: GameFamily.Cooperative,
              gameClassification: GameClassification.NoScore,
            )
          : BoardGameSettings(
              gameFamily:
                  isLowest ?? play.isLowest ? GameFamily.LowestScore : GameFamily.HighestScore,
            ),
    );

/// How [player] did, for whoever they are on this phone.
Score scoreFromSharedPlay(
  SharedPlayPlayer player, {
  required String id,
  required String playerId,
  required String boardGameId,
  required bool isCoop,
  String? playthroughId,
}) =>
    Score(
      id: id,
      playerId: playerId,
      boardGameId: boardGameId,
      playthroughId: playthroughId,
      scoreGameResult: isCoop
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
    );
