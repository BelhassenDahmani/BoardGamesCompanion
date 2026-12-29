import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:clock/clock.dart';
import 'package:collection/collection.dart';
import 'package:fimber/fimber.dart';
import 'package:injectable/injectable.dart';
import 'package:mobx/mobx.dart';

import '../common/bgg_best_games.dart';
import '../models/bgg/ranked_game.dart';
import '../services/board_games_search_service.dart';
import '../services/file_service.dart';
import 'board_games_store.dart';

enum RankingFailure { noAnswer, incomplete }

/// The best games on BGG.
///
/// BGG doesn't tell apps which games these are, only the rank of the games they ask about. So this
/// asks about more games than needed, new ones included, and keeps the best. A ranking with a game
/// missing is never shown.
@singleton
class BggRankingStore {
  BggRankingStore(this._fileService, this._searchService, this._boardGamesStore);

  static const int numberOfGames = 100;
  static const int _numberOfCandidates = 200;
  static const int _maxAttempts = 3;

  /// The ranks hardly change, and BGG wants as few requests as possible.
  static const Duration _maxAge = Duration(days: 7);

  /// Text files are left out of the backups.
  static const String _fileName = 'bgg_ranking.txt';

  final FileService _fileService;
  final BoardGamesSearchService _searchService;
  final BoardGamesStore _boardGamesStore;

  /// Everything that BGG has described, even while the ranking is still loading.
  final ObservableMap<String, RankedGame> _games = ObservableMap();
  final ObservableList<RankedGame> _bestGames = ObservableList();
  final Observable<DateTime?> _updatedAt = Observable(null);
  final Observable<double?> _progress = Observable(null);
  final Observable<RankingFailure?> _failure = Observable(null);

  bool _isRead = false;

  /// Either all of the best games, best first, or nothing at all.
  List<RankedGame> get bestGames => _bestGames;

  DateTime? get updatedAt => _updatedAt.value;

  /// From 0 to 1, null when not loading.
  double? get progress => _progress.value;

  /// Why the last update has failed. The ranking from before stays.
  RankingFailure? get failure => _failure.value;

  RankedGame? game(String id) => _games[id];

  /// Asks BGG only when the last answer is old. [otherIds] are games that may have become good.
  Future<void> load(Iterable<String> otherIds) async {
    await _read();
    final updatedAt = this.updatedAt;
    if (updatedAt == null || clock.now().difference(updatedAt) >= _maxAge) {
      await refresh(otherIds);
    }
  }

  Future<void> refresh(Iterable<String> otherIds) async {
    if (progress != null) {
      return;
    }

    runInAction(() {
      _progress.value = 0;
      _failure.value = null;
    });
    try {
      final games = <String, RankedGame>{};
      await _describe(_likelyIds(otherIds), games);
      if (_best(games.values) == null) {
        // A game has come from far behind, so it takes a wider search
        await _describe(_otherIds().difference(games.keys.toSet()), games);
      }

      final bestGames = _best(games.values);
      if (bestGames == null) {
        runInAction(() => _failure.value = RankingFailure.incomplete);
        return;
      }

      runInAction(() {
        _games
          ..clear()
          ..addAll(games);
        _bestGames
          ..clear()
          ..addAll(bestGames);
        _updatedAt.value = clock.now();
      });
      await _write();
    } catch (e, stack) {
      // Any problem with the connection or the token
      Fimber.w('Failed to load the ranking', ex: e, stacktrace: stack);
      runInAction(() => _failure.value = RankingFailure.noAnswer);
    } finally {
      runInAction(() => _progress.value = null);
    }
  }

  Future<void> _describe(Set<String> ids, Map<String, RankedGame> games) async {
    final batches = ids.slices(BoardGamesSearchService.maxNumberOfResults);
    for (final (index, batch) in batches.indexed) {
      final described = {
        for (final game in await _ranked(batch)) game.id: game,
      };
      games.addAll(described);
      runInAction(() {
        _games.addAll(described);
        _progress.value = (index + 1) / batches.length;
      });
    }
  }

  /// One slow answer is no reason to give up on all the others.
  Future<List<RankedGame>> _ranked(List<String> ids) async {
    for (var attempt = 1; attempt < _maxAttempts; attempt++) {
      try {
        return await _searchService.ranked(ids);
      } on TimeoutException {
        Fimber.d('BGG is slow, attempt $attempt');
      }
    }

    return _searchService.ranked(ids);
  }

  /// Null unless every single rank is there exactly once.
  static List<RankedGame>? _best(Iterable<RankedGame> games) {
    final bestGames = _byRank(games).takeWhile((game) => game.rank! <= numberOfGames).toList();
    final isComplete = bestGames.length == numberOfGames &&
        bestGames.indexed.every((entry) => entry.$2.rank == entry.$1 + 1);
    return isComplete ? bestGames : null;
  }

  static List<RankedGame> _byRank(Iterable<RankedGame> games) =>
      games.where((game) => (game.rank ?? 0) > 0).sortedBy<num>((game) => game.rank!);

  Set<String> _likelyIds(Iterable<String> otherIds) => {
        if (updatedAt == null)
          ...bggBestGameIds.take(_numberOfCandidates)
        else
          ..._byRank(_games.values).take(_numberOfCandidates).map((game) => game.id),
        ...otherIds,
      };

  /// Popular games of the last weeks are on this phone too.
  Set<String> _otherIds() => {
        ...bggBestGameIds,
        ..._games.keys,
        for (final game in _boardGamesStore.allBoardGames)
          if (!game.isCreatedByUser) game.id,
      };

  Future<void> _read() async {
    if (_isRead) {
      return;
    }

    _isRead = true;
    final file = await _file();
    if (!file.existsSync()) {
      return;
    }

    try {
      final json = jsonDecode(await file.readAsString()) as Map<String, dynamic>;
      final games = [
        for (final game in json['games'] as List<dynamic>)
          RankedGame.fromJson(game as Map<String, dynamic>),
      ];
      final updatedAt = DateTime.parse(json['updatedAt'] as String);
      final bestGames = _best(games);
      if (bestGames == null) {
        return;
      }

      runInAction(() {
        _games.addAll({for (final game in games) game.id: game});
        _bestGames.addAll(bestGames);
        _updatedAt.value = updatedAt;
      });
    } catch (e, stack) {
      Fimber.w('Failed to read the ranking', ex: e, stacktrace: stack);
    }
  }

  Future<void> _write() async {
    final file = await _file();
    await file.writeAsString(
      jsonEncode({
        'updatedAt': updatedAt!.toIso8601String(),
        'games': [for (final game in _games.values) game.toJson()],
      }),
      flush: true,
    );
  }

  Future<File> _file() async => File(await _fileService.createDocumentsFilePath(_fileName));
}
