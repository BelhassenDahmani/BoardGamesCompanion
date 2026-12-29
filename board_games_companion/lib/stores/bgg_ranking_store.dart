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

/// The best games on BGG.
///
/// BGG doesn't tell apps which games these are, only the rank of the games they ask about. So this
/// asks about more games than needed, new ones included, and keeps the best.
@singleton
class BggRankingStore {
  BggRankingStore(this._fileService, this._searchService, this._boardGamesStore);

  static const int numberOfGames = 100;
  static const int _numberOfCandidates = 200;

  /// The ranks hardly change, and BGG wants as few requests as possible.
  static const Duration _maxAge = Duration(days: 7);

  /// Text files are left out of the backups.
  static const String _fileName = 'bgg_ranking.txt';

  final FileService _fileService;
  final BoardGamesSearchService _searchService;
  final BoardGamesStore _boardGamesStore;

  final ObservableMap<String, RankedGame> _games = ObservableMap();
  final Observable<DateTime?> _updatedAt = Observable(null);
  final Observable<double?> _progress = Observable(null);
  final Observable<bool> _hasFailed = Observable(false);

  bool _isRead = false;

  /// Best first. Has gaps while loading for the first time.
  List<RankedGame> get bestGames => [
        for (final game in _byRank)
          if (game.rank! <= numberOfGames) game,
      ];

  /// Games that BGG has among the best, but that this app doesn't know of.
  int get numberOfUnknownGames =>
      updatedAt == null ? 0 : numberOfGames - bestGames.map((game) => game.rank).toSet().length;

  DateTime? get updatedAt => _updatedAt.value;

  /// From 0 to 1, null when not loading.
  double? get progress => _progress.value;
  bool get hasFailed => _hasFailed.value;

  RankedGame? game(String id) => _games[id];

  List<RankedGame> get _byRank =>
      _games.values.where((game) => (game.rank ?? 0) > 0).sortedBy<num>((game) => game.rank!);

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
      _hasFailed.value = false;
    });
    try {
      final batches = _candidates(otherIds).slices(BoardGamesSearchService.maxNumberOfResults);
      final games = <RankedGame>[];
      final isFirstTime = updatedAt == null;
      for (final (index, ids) in batches.indexed) {
        games.addAll(await _searchService.ranked(ids));
        runInAction(() {
          _progress.value = (index + 1) / batches.length;
          if (isFirstTime) {
            _add(games);
          }
        });
      }
      if (games.isEmpty) {
        throw const FormatException('BGG has no games');
      }

      runInAction(() {
        _games.clear();
        _add(games);
        _updatedAt.value = clock.now();
      });
      await _write();
    } catch (e, stack) {
      // Any problem with the connection or the token, what was there before is still good
      Fimber.w('Failed to load the ranking', ex: e, stacktrace: stack);
      runInAction(() => _hasFailed.value = true);
    } finally {
      runInAction(() => _progress.value = null);
    }
  }

  void _add(List<RankedGame> games) =>
      _games.addAll({for (final game in games) game.id: game});

  Set<String> _candidates(Iterable<String> otherIds) => {
        if (updatedAt == null)
          ...bggBestGameIds
        else
          ..._byRank.take(_numberOfCandidates).map((game) => game.id),
        ...otherIds,
        for (final game in _boardGamesStore.allBoardGames)
          if (game.isInAnyCollection &&
              (game.rank ?? 0) > 0 &&
              game.rank! <= _numberOfCandidates)
            game.id,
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
      runInAction(() {
        _add(games);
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
