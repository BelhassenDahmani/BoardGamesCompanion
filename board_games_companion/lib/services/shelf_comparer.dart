import 'dart:async';
import 'dart:io';

import 'package:collection/collection.dart';
import 'package:http/http.dart' show ClientException;
import 'package:injectable/injectable.dart';

import '../common/app_text.dart';
import '../common/enums/collection_type.dart';
import '../extensions/board_game_extentions.dart';
import '../models/api/search/board_game_search_dto.dart';
import '../models/hive/board_game_details.dart';
import '../models/shelf_scan.dart';
import '../stores/board_games_store.dart';
import '../utilities/title_matcher.dart';
import 'bgg_token_service.dart';
import 'board_games_search_service.dart';

/// Tells which games of a shelf are missing in the collection, and adds them.
@singleton
class ShelfComparer {
  ShelfComparer(this._searchService, this._boardGamesStore, this._tokenService);

  static const int _maxCandidates = 8;

  final BoardGamesSearchService _searchService;
  final BoardGamesStore _boardGamesStore;
  final BggTokenService _tokenService;

  /// What was found before, for comparing the same photos with the games of somebody else.
  final Map<String, Map<String, int>> _foundRanks = {};

  static bool _isMine(BoardGameDetails game) => game.isOwned ?? false;

  BoardGameDetails? gameOf(String id) => _boardGamesStore.allBoardGamesMap[id];

  Future<ShelfComparison> compare(
    List<ShelfTitle> titles, {
    bool Function(BoardGameDetails game) isThere = _isMine,
    void Function(int done, int total)? onProgress,
  }) async {
    final ownedGames = _boardGamesStore.allBoardGames.where(isThere).toList();
    final ownedIds = {for (final game in ownedGames) game.id};
    final ownedNames = <String>{};
    final titlesToFind = <ShelfTitle>[];
    final ownedByTitle = {for (final game in ownedGames) simplifyTitle(game.name): game.name};
    for (final title in titles) {
      final ownedName = ownedByTitle[simplifyTitle(title.name)];
      ownedName == null ? titlesToFind.add(title) : ownedNames.add(ownedName);
    }

    String? problem;
    final ranksByTitle = <ShelfTitle, Map<String, int>>{};
    final gamesById = <String, BoardGameSearchResultDto>{};
    if (titlesToFind.isNotEmpty && !_tokenService.hasToken) {
      problem = AppText.bggSyncTokenMissing;
    } else {
      try {
        for (final (index, title) in titlesToFind.indexed) {
          onProgress?.call(index, titlesToFind.length);
          ranksByTitle[title] = _foundRanks[title.name] ??= await _find(title.name);
        }
      } on Exception catch (e) {
        problem = _messageOf(e);
      }
      try {
        final ids = ranksByTitle.values.expand((ranks) => ranks.keys).toSet().toList();
        for (final game in await _searchService.describe(ids)) {
          gamesById[game.id] = game;
        }
      } on Exception catch (e) {
        problem ??= _messageOf(e);
      }
    }

    final missing = <String, ShelfMatch>{};
    final unknown = <ShelfTitle>[];
    for (final title in titlesToFind) {
      final ranks = ranksByTitle[title] ?? const <String, int>{};
      final candidates = _sort(ranks, gamesById);
      // Another edition with the same name is still the same game
      final bestRank = candidates.isEmpty ? null : ranks[candidates.first.id];
      final owned = candidates
          .firstWhereOrNull((game) => ranks[game.id] == bestRank && ownedIds.contains(game.id));
      if (owned != null) {
        ownedNames.add(owned.name);
      } else if (candidates.isNotEmpty) {
        missing.putIfAbsent(
          candidates.first.id,
          () => ShelfMatch(
            title: ShelfTitle(
              name: title.name,
              // The name on BGG has to be the one on the box
              isSure: title.isSure && bestRank == 0,
            ),
            candidates: candidates,
            game: candidates.first,
          ),
        );
      } else {
        final ownedGame =
            ownedGames.firstWhereOrNull((game) => isSameOrLongerTitle(game.name, title.name));
        ownedGame == null ? unknown.add(title) : ownedNames.add(ownedGame.name);
      }
    }

    return ShelfComparison(
      missing: missing.values.toList(),
      unknown: unknown,
      ownedNames: ownedNames.sortedBy((name) => name.toLowerCase()),
      problem: problem,
    );
  }

  /// Adds the games to a collection, returns how many are new in it. What BGG knows about their
  /// expansions follows, it links the ones on the shelf to their base games.
  Future<int> add(
    List<BoardGameSearchResultDto> games, {
    CollectionType collection = CollectionType.owned,
    void Function(int done, int total)? onProgress,
  }) async {
    final addedIds = <String>[];
    for (final (index, game) in games.indexed) {
      onProgress?.call(index, 2 * games.length);
      final boardGame =
          _boardGamesStore.allBoardGamesMap[game.id] ?? BoardGameDetails.fromSearchResult(game);
      final isThere =
          collection == CollectionType.friends ? boardGame.isFriends : boardGame.isOwned;
      if (isThere ?? false) {
        continue;
      }

      await _boardGamesStore.addOrUpdateBoardGame(boardGame.toggleCollection(collection));
      addedIds.add(game.id);
    }
    for (final (index, id) in addedIds.indexed) {
      onProgress?.call(games.length + index, 2 * games.length);
      await _boardGamesStore.refreshBoardGameDetails(id);
    }

    return addedIds.length;
  }

  /// Ids of the games with that name, 0 for the same one, more when it only looks like it.
  Future<Map<String, int>> _find(String name) async {
    final ranks = await _searchService.rankIds(name, simplify: simplifyTitle);
    final shortName = titleWithoutSubtitle(name);
    if (ranks.isNotEmpty || shortName == null) {
      return _best(ranks);
    }

    // At least the game without its subtitle, the user sees that it isn't sure
    final shortRanks = await _searchService.rankIds(shortName, simplify: simplifyTitle);
    return _best(shortRanks.map((id, rank) => MapEntry(id, rank + 1)));
  }

  Map<String, int> _best(Map<String, int> ranks) =>
      Map.fromEntries(ranks.entries.sortedBy<num>((entry) => entry.value).take(_maxCandidates));

  /// The same name first, then what most people play.
  List<BoardGameSearchResultDto> _sort(
    Map<String, int> ranks,
    Map<String, BoardGameSearchResultDto> gamesById,
  ) {
    const unranked = 1 << 30;
    return ranks.keys.map((id) => gamesById[id]).nonNulls.toList()
      ..sort((game, otherGame) {
        final comparison = ranks[game.id]!.compareTo(ranks[otherGame.id]!);
        return comparison != 0
            ? comparison
            : (game.rank ?? unranked).compareTo(otherGame.rank ?? unranked);
      });
  }

  String _messageOf(Exception exception) => switch (exception) {
        BggSearchException(:final statusCode)
            when statusCode == HttpStatus.unauthorized || statusCode == HttpStatus.forbidden =>
          AppText.bggSyncTokenRefused,
        SocketException() || ClientException() || TimeoutException() =>
          AppText.communityErrorOffline,
        _ => AppText.shelfErrorBgg,
      };
}
