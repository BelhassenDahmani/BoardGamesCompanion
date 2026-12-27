import 'package:flutter/foundation.dart';

import '../extensions/string_extensions.dart';
import '../pages/plays/board_game_playthrough.dart';
import '../utilities/player_statistics_calculator.dart';
import 'play_stats_filter.dart';

enum PlaysSort { newest, oldest, longest, highestScore, game }

/// Everything the user can look for in a list of plays.
@immutable
class PlaySearch {
  const PlaySearch({
    this.query = '',
    this.filter = const PlayStatsFilter(),
    this.playerIds = const {},
    this.winnerId,
    this.isOnlyWithNotes = false,
    this.isOnlyWithExpansions = false,
    this.sort = PlaysSort.newest,
  });

  /// Words from the name of the game, its expansions, the players or the notes.
  final String query;
  final PlayStatsFilter filter;

  /// Players who all took part in the play.
  final Set<String> playerIds;
  final String? winnerId;
  final bool isOnlyWithNotes;
  final bool isOnlyWithExpansions;
  final PlaysSort sort;

  int get numberOfFilters => [
        filter.boardGameId != null,
        filter.period != PlayStatsPeriod.allTime,
        filter.playType != PlayType.all,
        filter.numberOfPlayers != null,
        winnerId != null,
        isOnlyWithNotes,
        isOnlyWithExpansions,
      ].where((isActive) => isActive).length + playerIds.length;

  bool get isActive => query.trim().isNotEmpty || numberOfFilters > 0;

  PlaySearch copyWith({
    String? query,
    PlayStatsFilter? filter,
    Set<String>? playerIds,
    String? Function()? winnerId,
    bool? isOnlyWithNotes,
    bool? isOnlyWithExpansions,
    PlaysSort? sort,
  }) =>
      PlaySearch(
        query: query ?? this.query,
        filter: filter ?? this.filter,
        playerIds: playerIds ?? this.playerIds,
        winnerId: winnerId == null ? this.winnerId : winnerId(),
        isOnlyWithNotes: isOnlyWithNotes ?? this.isOnlyWithNotes,
        isOnlyWithExpansions: isOnlyWithExpansions ?? this.isOnlyWithExpansions,
        sort: sort ?? this.sort,
      );

  /// Returns the matching [plays] in the requested order.
  List<BoardGamePlaythrough> apply(
    List<BoardGamePlaythrough> plays, {
    required List<String> Function(String playthroughId) expansionNamesOf,
    required DateTime now,
  }) =>
      plays.where((play) => _matches(play, expansionNamesOf(play.playthrough.id), now)).toList()
        ..sort((play, otherPlay) {
          final comparison = _compare(play, otherPlay);
          return comparison != 0
              ? comparison
              : otherPlay.playthrough.startDate.compareTo(play.playthrough.startDate);
        });

  bool _matches(BoardGamePlaythrough play, List<String> expansionNames, DateTime now) {
    final details = play.playthrough;
    final boardGame = play.boardGameDetails;
    if (!filter.matches(details.playthrough, boardGame, now) ||
        !details.playthrough.playerIds.toSet().containsAll(playerIds) ||
        (isOnlyWithNotes && !details.hasNotes) ||
        (isOnlyWithExpansions && expansionNames.isEmpty)) {
      return false;
    }

    if (winnerId != null) {
      final scores = details.playerScores.map((playerScore) => playerScore.score);
      if (!(calculatePlayResult(winnerId!, scores, boardGame)?.isWin ?? false)) {
        return false;
      }
    }

    return query.trim().isEmpty ||
        matchesSearchQuery(
          [
            boardGame.name,
            ...expansionNames,
            ...details.playerScores.map((playerScore) => playerScore.player?.name ?? ''),
            ...?details.notes?.map((note) => note.text),
          ].join(' '),
          query,
        );
  }

  int _compare(BoardGamePlaythrough play, BoardGamePlaythrough otherPlay) => switch (sort) {
        PlaysSort.newest => 0,
        PlaysSort.oldest => play.playthrough.startDate.compareTo(otherPlay.playthrough.startDate),
        PlaysSort.longest => otherPlay.playthrough.duration.compareTo(play.playthrough.duration),
        PlaysSort.highestScore => _highestScore(otherPlay).compareTo(_highestScore(play)),
        PlaysSort.game => play.boardGameDetails.name
            .toLowerCase()
            .compareTo(otherPlay.boardGameDetails.name.toLowerCase()),
      };

  /// Plays without points go to the bottom of the list.
  double _highestScore(BoardGamePlaythrough play) => play.playthrough.playerScores
      .map((playerScore) => playerScore.score.score ?? double.negativeInfinity)
      .fold(double.negativeInfinity, (highest, score) => score > highest ? score : highest);
}
