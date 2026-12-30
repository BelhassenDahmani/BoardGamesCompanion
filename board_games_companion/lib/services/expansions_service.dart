import 'package:collection/collection.dart';
import 'package:injectable/injectable.dart';

import '../common/enums/game_family.dart';
import '../models/hive/board_game_details.dart';
import '../models/hive/playthrough.dart';
import '../stores/board_games_store.dart';
import '../stores/player_extras_store.dart';
import '../stores/playthroughs_store.dart';
import '../stores/scores_store.dart';

/// Links expansions to their base games.
///
/// A play belongs to the base game only and lists the expansions that were on the table, so that
/// a single evening never counts more than once.
///
/// Reads from the observable stores, so the widgets need to call it from within an Observer.
@singleton
class ExpansionsService {
  ExpansionsService(
    this._boardGamesStore,
    this._playthroughsStore,
    this._scoresStore,
    this._extrasStore,
  );

  final BoardGamesStore _boardGamesStore;
  final PlaythroughsStore _playthroughsStore;
  final ScoresStore _scoresStore;
  final PlayerExtrasStore _extrasStore;

  Map<String, BoardGameDetails> get boardGamesById => _boardGamesStore.allBoardGamesMap;

  /// The base game of an expansion.
  ///
  /// Null when the game isn't an expansion, its base game isn't in the app or the user wants to
  /// keep the two apart.
  BoardGameDetails? baseGameOf(String boardGameId) {
    final linkedBaseGameId = _extrasStore.baseGameIds[boardGameId];
    if (linkedBaseGameId != null) {
      return _boardGamesStore.allBoardGamesMap[linkedBaseGameId];
    }

    return _baseGamesFromBgg(boardGameId).firstOrNull;
  }

  /// BGG calls the game an expansion, but there is no base game for it in the app.
  bool isMissingBaseGame(BoardGameDetails boardGame) =>
      (boardGame.isExpansion ?? false) &&
      !_extrasStore.baseGameIds.containsKey(boardGame.id) &&
      baseGameOf(boardGame.id) == null;

  /// Expansions of a base game sorted by name, with the ones from the user's collections first.
  List<BoardGameDetails> expansionsOf(String baseGameId) {
    final boardGamesById = _boardGamesStore.allBoardGamesMap;
    final baseGame = boardGamesById[baseGameId];
    if (baseGame == null || (baseGame.isExpansion ?? false)) {
      return [];
    }

    final expansionIdsFromBgg = baseGame.expansions.map((expansion) => expansion.id).toSet();
    return _boardGamesStore.allBoardGames.where((boardGame) {
      final linkedBaseGameId = _extrasStore.baseGameIds[boardGame.id];
      return linkedBaseGameId != null
          ? linkedBaseGameId == baseGameId
          : _isExpansionOf(boardGame, baseGame, expansionIdsFromBgg);
    }).toList()
      ..sort((expansion, otherExpansion) {
        if (expansion.isInAnyCollection != otherExpansion.isInAnyCollection) {
          return expansion.isInAnyCollection ? -1 : 1;
        }

        return _compareNames(expansion, otherExpansion);
      });
  }

  /// Expansions that the user has or played, sorted by name.
  List<BoardGameDetails> get myExpansions {
    final playedIds = _playthroughsStore.playthroughs.map((p) => p.boardGameId).toSet();
    return _boardGamesStore.allBoardGames
        .where((boardGame) => boardGame.isInAnyCollection || playedIds.contains(boardGame.id))
        .where((boardGame) =>
            (boardGame.isExpansion ?? false) || baseGameOf(boardGame.id) != null)
        .toList()
      ..sort(_compareNames);
  }

  /// Games that [expansion] could belong to. The ones with a similar name go first.
  List<BoardGameDetails> possibleBaseGames(BoardGameDetails expansion) {
    final name = expansion.name.toLowerCase();
    bool isSimilar(BoardGameDetails boardGame) => name.startsWith(boardGame.name.toLowerCase());

    return _boardGamesStore.allBoardGames
        .where((boardGame) =>
            boardGame.id != expansion.id &&
            boardGame.isInAnyCollection &&
            !(boardGame.isExpansion ?? false) &&
            baseGameOf(boardGame.id) == null)
        .toList()
      ..sort((game, otherGame) {
        if (isSimilar(game) != isSimilar(otherGame)) {
          return isSimilar(game) ? -1 : 1;
        }

        return _compareNames(game, otherGame);
      });
  }

  /// Names of the expansions used in a play.
  List<String> expansionNames(String playthroughId) =>
      _extrasStore.expansionNames(playthroughId, _boardGamesStore.allBoardGamesMap);

  Set<String> expansionIds(String playthroughId) =>
      {...?_extrasStore.expansionIds[playthroughId]};

  Future<void> setExpansionIds(String playthroughId, Set<String> expansionIds) =>
      _extrasStore.setExpansionIds(playthroughId, expansionIds.toList());

  Future<void> linkToBaseGame(String expansionId, String baseGameId) async {
    await _extrasStore.setBaseGameId(expansionId, baseGameId);
    final expansion = _boardGamesStore.allBoardGamesMap[expansionId];
    if (expansion != null && !(expansion.isExpansion ?? false)) {
      await _boardGamesStore.addOrUpdateBoardGame(expansion.copyWith(isExpansion: true));
    }
  }

  /// For the expansions that can be played on their own.
  Future<void> keepSeparate(String expansionId) =>
      _extrasStore.setBaseGameId(expansionId, PlayerExtrasStore.noBaseGameId);

  /// Plays recorded on the game itself. An expansion with a base game should have none.
  List<Playthrough> separatePlays(String expansionId) => _playthroughsStore.playthroughs
      .where((playthrough) => playthrough.boardGameId == expansionId)
      .toList();

  /// The results would change their meaning when moved to a game that is scored in another way.
  bool isScoredDifferently(BoardGameDetails expansion, BoardGameDetails baseGame) =>
      !_canTakeOverSettings(expansion, baseGame) &&
      _gameFamilyOf(expansion) != _gameFamilyOf(baseGame);

  /// Moves the plays recorded on the expansion to its base game. Returns the number of plays.
  Future<int> mergeIntoBaseGame(String expansionId) async {
    final expansion = _boardGamesStore.allBoardGamesMap[expansionId];
    final baseGame = baseGameOf(expansionId);
    if (expansion == null || baseGame == null || isScoredDifferently(expansion, baseGame)) {
      return 0;
    }

    if (_canTakeOverSettings(expansion, baseGame)) {
      await _boardGamesStore.addOrUpdateBoardGame(baseGame.copyWith(settings: expansion.settings));
    }

    final playthroughs = separatePlays(expansionId);
    for (final playthrough in playthroughs) {
      // The note about the move goes first. If anything fails later on, it can still be undone.
      await _extrasStore.setMovedFrom(playthrough.id, expansionId);
      await _extrasStore.setExpansionIds(
        playthrough.id,
        {...expansionIds(playthrough.id), expansionId}.toList(),
      );
      await _movePlay(playthrough, baseGame.id);
    }

    return playthroughs.length;
  }

  bool get canUndoMerge => _extrasStore.movedFrom.isNotEmpty;

  /// Moves all merged plays back to their expansions. Returns the number of plays.
  Future<int> undoMerge() async {
    var numberOfPlays = 0;
    for (final entry in Map<String, String>.of(_extrasStore.movedFrom).entries) {
      final playthrough =
          _playthroughsStore.playthroughs.firstWhereOrNull((p) => p.id == entry.key);
      if (playthrough != null) {
        await _movePlay(playthrough, entry.value);
        await _extrasStore.setExpansionIds(
          playthrough.id,
          (expansionIds(playthrough.id)..remove(entry.value)).toList(),
        );
        numberOfPlays++;
      }
      await _extrasStore.setMovedFrom(entry.key, null);
    }

    return numberOfPlays;
  }

  /// Results only keep their meaning in a game that is scored in the same way.
  bool canMoveGame(BoardGameDetails game, BoardGameDetails newGame) =>
      game.id != newGame.id &&
      (separatePlays(newGame.id).isEmpty || _gameFamilyOf(game) == _gameFamilyOf(newGame));

  /// Moves the plays to another edition of the game, and with [isWholeGame] also its place in the
  /// collections, its owners, guides and expansions. When it fails, it can be done again.
  Future<bool> moveGame(String gameId, String newGameId, {required bool isWholeGame}) async {
    final game = _boardGamesStore.allBoardGamesMap[gameId];
    var newGame = _boardGamesStore.allBoardGamesMap[newGameId];
    if (game == null || newGame == null || !canMoveGame(game, newGame)) {
      return false;
    }

    final playthroughs = separatePlays(gameId);
    final playedExpansionIds = playthroughs.expand((play) => expansionIds(play.id)).toSet();
    final movedExpansionIds = expansionsOf(gameId)
        .where((expansion) =>
            expansion.isInAnyCollection || playedExpansionIds.contains(expansion.id))
        .map((expansion) => expansion.id)
        .where((id) => id != newGameId)
        .toList();
    if (separatePlays(newGameId).isEmpty && game.settings != null) {
      newGame = newGame.copyWith(settings: game.settings);
      await _boardGamesStore.addOrUpdateBoardGame(newGame);
    }

    for (final playthrough in playthroughs) {
      if (!await _movePlay(playthrough, newGameId)) {
        return false;
      }
    }
    if (!isWholeGame) {
      return true;
    }

    await _extrasStore.replaceGame(gameId, newGame, expansionIds: movedExpansionIds);
    final isOwned = (newGame.isOwned ?? false) || (game.isOwned ?? false);
    final isFriends = !isOwned && ((newGame.isFriends ?? false) || (game.isFriends ?? false));
    await _boardGamesStore.addOrUpdateBoardGame(newGame.copyWith(
      isOwned: isOwned,
      isFriends: isFriends,
      isOnWishlist: !isOwned && ((newGame.isOnWishlist ?? false) || (game.isOnWishlist ?? false)),
    ));
    await _boardGamesStore.addOrUpdateBoardGame(
      game.copyWith(isOwned: false, isFriends: false, isOnWishlist: false),
    );
    return true;
  }

  Future<bool> _movePlay(Playthrough playthrough, String boardGameId) async {
    final scores =
        _scoresStore.scores.where((score) => score.playthroughId == playthrough.id).toList();
    for (final score in scores) {
      await _scoresStore.addOrUpdateScore(score.copyWith(boardGameId: boardGameId));
    }
    return _playthroughsStore.updatePlaythrough(playthrough.copyWith(boardGameId: boardGameId));
  }

  List<BoardGameDetails> _baseGamesFromBgg(String boardGameId) {
    final boardGame = _boardGamesStore.allBoardGamesMap[boardGameId];
    if (boardGame == null) {
      return [];
    }

    return _boardGamesStore.allBoardGames
        .where((baseGame) => _isExpansionOf(
              boardGame,
              baseGame,
              baseGame.expansions.map((expansion) => expansion.id).toSet(),
            ))
        .toList()
      ..sort((game, otherGame) {
        // Some expansions fit several base games, the user most likely plays with an owned one
        final comparison = _collectionRank(game).compareTo(_collectionRank(otherGame));
        return comparison != 0 ? comparison : _compareNames(game, otherGame);
      });
  }

  /// On BGG a base game lists its expansions, and an expansion lists its base games in the very
  /// same place. That's why a link means nothing without knowing which of the two is the expansion.
  bool _isExpansionOf(
    BoardGameDetails boardGame,
    BoardGameDetails baseGame,
    Set<String> baseGameLinks,
  ) {
    final isBoardGameExpansion = boardGame.isExpansion ?? false;
    if (boardGame.id == baseGame.id ||
        (baseGame.isExpansion ?? false) ||
        (!isBoardGameExpansion && baseGame.isExpansion == null)) {
      return false;
    }

    return baseGameLinks.contains(boardGame.id) ||
        (isBoardGameExpansion && boardGame.expansions.any((link) => link.id == baseGame.id));
  }

  /// When only the expansion was ever played, only the expansion knows how the game is scored.
  bool _canTakeOverSettings(BoardGameDetails expansion, BoardGameDetails baseGame) =>
      baseGame.settings == null && expansion.settings != null && separatePlays(baseGame.id).isEmpty;

  int _compareNames(BoardGameDetails game, BoardGameDetails otherGame) =>
      game.name.toLowerCase().compareTo(otherGame.name.toLowerCase());

  int _collectionRank(BoardGameDetails boardGame) => (boardGame.isOwned ?? false)
      ? 0
      : boardGame.isInAnyCollection
          ? 1
          : 2;

  GameFamily _gameFamilyOf(BoardGameDetails boardGame) =>
      boardGame.settings?.gameFamily ?? GameFamily.HighestScore;
}
