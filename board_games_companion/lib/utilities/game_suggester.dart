import 'dart:math';

import 'package:collection/collection.dart';
import 'package:flutter/foundation.dart';

import '../models/hive/board_game_details.dart';
import '../models/hive/playthrough.dart';
import '../models/play_stats_filter.dart';

enum SuggestionsSort { longestAgo, mostPlayedTogether, shortest, longest, bestRated, name }

enum GameComplexity { any, light, medium, heavy }

/// Who is at the table and what they are up for.
@immutable
class SuggestionCriteria {
  const SuggestionCriteria({
    this.playerIds = const {},
    this.guests = 0,
    this.maxMinutes,
    this.playType = PlayType.all,
    this.complexity = GameComplexity.any,
    this.isOnlyNeverTogether = false,
    this.isOnlyOwned = false,
  });

  final Set<String> playerIds;

  /// People at the table who aren't in the app.
  final int guests;
  final int? maxMinutes;
  final PlayType playType;
  final GameComplexity complexity;
  final bool isOnlyNeverTogether;

  /// Leaves out the games of friends.
  final bool isOnlyOwned;

  int get numberOfPlayers => playerIds.length + guests;

  SuggestionCriteria copyWith({
    Set<String>? playerIds,
    int? guests,
    int? Function()? maxMinutes,
    PlayType? playType,
    GameComplexity? complexity,
    bool? isOnlyNeverTogether,
    bool? isOnlyOwned,
  }) =>
      SuggestionCriteria(
        playerIds: playerIds ?? this.playerIds,
        guests: guests ?? this.guests,
        maxMinutes: maxMinutes == null ? this.maxMinutes : maxMinutes(),
        playType: playType ?? this.playType,
        complexity: complexity ?? this.complexity,
        isOnlyNeverTogether: isOnlyNeverTogether ?? this.isOnlyNeverTogether,
        isOnlyOwned: isOnlyOwned ?? this.isOnlyOwned,
      );
}

@immutable
class GameSuggestion {
  const GameSuggestion({
    required this.boardGame,
    required this.minPlayers,
    required this.maxPlayers,
    required this.minutes,
    required this.isMeasured,
    required this.neededExpansions,
    required this.playsTogether,
    required this.lastPlayedTogether,
    required this.playsByPlayerId,
  });

  final BoardGameDetails boardGame;
  final int? minPlayers;
  final int? maxPlayers;

  /// Null when nobody knows how long it takes.
  final int? minutes;

  /// Whether [minutes] come from the recorded plays instead of the box.
  final bool isMeasured;

  /// Expansions that make room for this many players.
  final List<BoardGameDetails> neededExpansions;
  final int playsTogether;
  final DateTime? lastPlayedTogether;

  /// Plays of the players at the table, only the ones who know the game.
  final Map<String, int> playsByPlayerId;

  int get _experience => playsByPlayerId.values.sum;
}

/// Plays shorter or longer than that were most likely never stopped or logged afterwards.
const Duration _shortestPlay = Duration(minutes: 5);
const Duration _longestPlay = Duration(hours: 12);
const int _minimumMeasuredPlays = 2;

List<GameSuggestion> suggestGames({
  required Iterable<BoardGameDetails> boardGames,
  required Iterable<Playthrough> finishedPlaythroughs,
  required List<BoardGameDetails> Function(String boardGameId) ownedExpansionsOf,
  required SuggestionCriteria criteria,
  SuggestionsSort sort = SuggestionsSort.longestAgo,
}) {
  final playsByGameId =
      groupBy(finishedPlaythroughs, (Playthrough playthrough) => playthrough.boardGameId);
  final suggestions = <GameSuggestion>[];
  for (final boardGame in boardGames) {
    final isOwned = boardGame.isOwned ?? false;
    final isAvailable = isOwned || (!criteria.isOnlyOwned && (boardGame.isFriends ?? false));
    if (!isAvailable || !_matchesKind(boardGame, criteria)) {
      continue;
    }

    final suggestion = _suggest(
      boardGame,
      playsByGameId[boardGame.id] ?? const [],
      ownedExpansionsOf(boardGame.id),
      criteria,
    );
    if (suggestion != null) {
      suggestions.add(suggestion);
    }
  }

  return suggestions
    ..sort((suggestion, otherSuggestion) => _compare(suggestion, otherSuggestion, sort));
}

GameSuggestion? _suggest(
  BoardGameDetails boardGame,
  List<Playthrough> plays,
  List<BoardGameDetails> expansions,
  SuggestionCriteria criteria,
) {
  // Whatever the box says, it was played with that many players
  final playedCounts = plays.map((play) => play.playerIds.length).where((count) => count > 0);
  final minPlayers = _known([boardGame.minPlayers, playedCounts.minOrNull])?.min;
  final maxPlayers = _known([boardGame.maxPlayers, playedCounts.maxOrNull])?.max;
  final numberOfPlayers = criteria.numberOfPlayers;
  var neededExpansions = const <BoardGameDetails>[];
  if (numberOfPlayers > 0) {
    if (minPlayers != null && numberOfPlayers < minPlayers) {
      return null;
    }
    if (maxPlayers != null && numberOfPlayers > maxPlayers) {
      neededExpansions = expansions
          .where((expansion) => (expansion.maxPlayers ?? 0) >= numberOfPlayers)
          .toList();
      if (neededExpansions.isEmpty) {
        return null;
      }
    }
  }

  final durations = plays
      .where((play) => play.endDate != null)
      .map((play) => play.endDate!.difference(play.startDate))
      .where((duration) => duration >= _shortestPlay && duration <= _longestPlay)
      .map((duration) => duration.inMinutes)
      .sorted((duration, otherDuration) => duration.compareTo(otherDuration));
  final isMeasured = durations.length >= _minimumMeasuredPlays;
  final boxMinutes = _known([boardGame.minPlaytime, boardGame.maxPlaytime])?.max;
  // The median, a single endless evening shouldn't matter
  final minutes = isMeasured ? durations[durations.length ~/ 2] : boxMinutes;
  if (criteria.maxMinutes != null && minutes != null && minutes > criteria.maxMinutes!) {
    return null;
  }

  final playsTogether =
      plays.where((play) => play.playerIds.toSet().containsAll(criteria.playerIds)).toList();
  if (criteria.isOnlyNeverTogether && playsTogether.isNotEmpty) {
    return null;
  }

  return GameSuggestion(
    boardGame: boardGame,
    minPlayers: minPlayers,
    maxPlayers: maxPlayers,
    minutes: minutes,
    isMeasured: isMeasured,
    neededExpansions: neededExpansions,
    playsTogether: playsTogether.length,
    lastPlayedTogether: playsTogether.map((play) => play.startDate).maxOrNull,
    playsByPlayerId: {
      for (final playerId in criteria.playerIds)
        if (plays.any((play) => play.playerIds.contains(playerId)))
          playerId: plays.where((play) => play.playerIds.contains(playerId)).length,
    },
  );
}

/// Zero means unknown on BGG.
List<int>? _known(List<int?> values) {
  final known = values.nonNulls.where((value) => value > 0).toList();
  return known.isEmpty ? null : known;
}

bool _matchesKind(BoardGameDetails boardGame, SuggestionCriteria criteria) {
  if (boardGame.isExpansion ?? false) {
    return false;
  }

  if (criteria.playType != PlayType.all &&
      (criteria.playType == PlayType.coop) != isCoopGame(boardGame)) {
    return false;
  }

  final weight = boardGame.avgWeight?.toDouble() ?? 0;
  return switch (criteria.complexity) {
    GameComplexity.any => true,
    GameComplexity.light => weight > 0 && weight < 2,
    GameComplexity.medium => weight >= 2 && weight < 3,
    GameComplexity.heavy => weight >= 3,
  };
}

int _compare(GameSuggestion suggestion, GameSuggestion otherSuggestion, SuggestionsSort sort) {
  final comparison = switch (sort) {
    SuggestionsSort.longestAgo => _compareLongestAgo(suggestion, otherSuggestion),
    SuggestionsSort.mostPlayedTogether =>
      otherSuggestion.playsTogether.compareTo(suggestion.playsTogether),
    SuggestionsSort.shortest => _compareUnknownLast(suggestion.minutes, otherSuggestion.minutes),
    SuggestionsSort.longest =>
      _compareUnknownLast(_negate(suggestion.minutes), _negate(otherSuggestion.minutes)),
    SuggestionsSort.bestRated => (otherSuggestion.boardGame.rating ?? 0)
        .compareTo(suggestion.boardGame.rating ?? 0),
    SuggestionsSort.name => 0,
  };
  return comparison != 0
      ? comparison
      : suggestion.boardGame.name
          .toLowerCase()
          .compareTo(otherSuggestion.boardGame.name.toLowerCase());
}

/// Games never played together go first, starting with the ones that somebody can explain.
int _compareLongestAgo(GameSuggestion suggestion, GameSuggestion otherSuggestion) {
  final date = suggestion.lastPlayedTogether;
  final otherDate = otherSuggestion.lastPlayedTogether;
  if (date == null && otherDate == null) {
    return otherSuggestion._experience.compareTo(suggestion._experience);
  }
  if (date == null || otherDate == null) {
    return date == null ? -1 : 1;
  }

  return date.compareTo(otherDate);
}

int? _negate(int? value) => value == null ? null : -value;

int _compareUnknownLast(int? value, int? otherValue) {
  if (value == null || otherValue == null) {
    return value == otherValue ? 0 : (value == null ? 1 : -1);
  }

  return value.compareTo(otherValue);
}

GameSuggestion pickRandomSuggestion(
  List<GameSuggestion> suggestions, {
  GameSuggestion? except,
  Random? random,
}) {
  final others = suggestions
      .where((suggestion) => suggestion.boardGame.id != except?.boardGame.id)
      .toList();
  final candidates = others.isEmpty ? suggestions : others;
  return candidates[(random ?? Random()).nextInt(candidates.length)];
}
