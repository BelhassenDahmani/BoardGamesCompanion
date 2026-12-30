import 'package:collection/collection.dart';

import '../common/enums/game_family.dart';
import '../models/hive/board_game_details.dart';
import '../models/hive/player.dart';
import '../models/hive/playthrough.dart';
import '../models/play_stats_filter.dart';
import '../models/player_profile_statistics.dart';
import '../pages/player_statistics/player_statistics_view_model.dart';

/// Two members against each other, seen from [player].
typedef Duel = ({Player player, HeadToHeadRecord record});

typedef BestScore = ({BoardGameDetails boardGame, Player player, String score, int plays});

/// Everything about the plays of a community at once.
class CommunityStatistics {
  CommunityStatistics(PlayerStatisticsViewModel viewModel, PlayStatsFilter filter, DateTime now)
      : plays = viewModel.everyPlay(filter)
          ..sort((play, other) => play.startDate.compareTo(other.startDate)) {
    games = viewModel.gamesOfEveryone(filter)
      ..sort((game, other) {
        final comparison = other.plays.compareTo(game.plays);
        return comparison != 0
            ? comparison
            : game.boardGame.name.toLowerCase().compareTo(other.boardGame.name.toLowerCase());
      });
    for (final player in viewModel.playersWithPlays) {
      final statistics = viewModel.statistics(player, filter);
      if (statistics != null) {
        statisticsByPlayer[player] = statistics;
        _findStreak(player, viewModel.plays(player, filter));
      }
    }
    _findDuels();
    _findBestScores();
    playsPerMonth = [
      for (var month = _months - 1; month >= 0; month--)
        _playsIn(DateTime(now.year, now.month - month)),
    ];
  }

  static const int _months = 12;

  /// Oldest first.
  final List<Playthrough> plays;

  /// Most played first.
  late final List<PlayedGame> games;
  final Map<Player, PlayerProfileStatistics> statisticsByPlayer = {};
  final List<BestScore> bestScores = [];

  /// The last twelve months, oldest first.
  late final List<PeriodPlays> playsPerMonth;

  /// Who has played together the most, null when nobody has.
  Duel? mostPlayedDuel;

  /// The one with the smallest lead.
  Duel? closestDuel;

  /// Competitive wins in a row.
  ({Player player, int wins})? longestStreak;

  Duration get playtime =>
      plays.fold(Duration.zero, (playtime, play) => playtime + durationOf(play));

  Playthrough? get longestPlay {
    final play = maxBy(plays, durationOf);
    return play == null || durationOf(play) == Duration.zero ? null : play;
  }

  /// From 1 for Monday to 7 for Sunday.
  int? get favouriteWeekday =>
      maxBy(groupBy(plays, (Playthrough play) => play.startDate.weekday).entries,
              (weekday) => weekday.value.length)
          ?.key;

  ({DateTime day, int plays})? get busiestDay {
    final day = maxBy(
      groupBy(
        plays,
        (Playthrough play) =>
            DateTime(play.startDate.year, play.startDate.month, play.startDate.day),
      ).entries,
      (day) => day.value.length,
    );
    return day == null ? null : (day: day.key, plays: day.value.length);
  }

  static Duration durationOf(Playthrough play) =>
      (play.endDate ?? play.startDate).difference(play.startDate);

  PeriodPlays _playsIn(DateTime month) => PeriodPlays(
        start: month,
        plays: plays
            .where((play) =>
                play.startDate.year == month.year && play.startDate.month == month.month)
            .length,
      );

  /// The [plays] come with the most recent first.
  void _findStreak(Player player, List<PlayerPlay> plays) {
    var wins = 0;
    for (final play in plays.reversed) {
      final result = play.result;
      if (result == null || result.isCoop) {
        continue;
      }

      wins = result.isWin ? wins + 1 : 0;
      if (wins > (longestStreak?.wins ?? 0)) {
        longestStreak = (player: player, wins: wins);
      }
    }
  }

  void _findDuels() {
    final duels = <Duel>[
      for (final MapEntry(key: player, value: statistics) in statisticsByPlayer.entries)
        for (final record in statistics.headToHeadRecords)
          // Every pair comes twice, once from each side
          if (player.id.compareTo(record.opponent.id) < 0) (player: player, record: record),
    ];
    mostPlayedDuel = maxBy(duels, (duel) => duel.record.sharedPlays);
    closestDuel = duels
        .where((duel) => duel.record.competitivePlays >= _minimumDuelPlays)
        .sorted((duel, other) {
      final comparison = _leadOf(duel).compareTo(_leadOf(other));
      return comparison != 0
          ? comparison
          : other.record.competitivePlays.compareTo(duel.record.competitivePlays);
    }).firstOrNull;
  }

  static const int _minimumDuelPlays = 3;

  double _leadOf(Duel duel) =>
      (duel.record.wins - duel.record.losses).abs() / duel.record.competitivePlays;

  void _findBestScores() {
    for (final game in games) {
      final isLowest = game.boardGame.settings?.gameFamily == GameFamily.LowestScore;
      final scores = [
        for (final MapEntry(key: player, value: statistics) in statisticsByPlayer.entries)
          for (final playerGame in statistics.games)
            if (playerGame.boardGame.id == game.boardGame.id && playerGame.bestScore != null)
              (player: player, game: playerGame),
      ].sortedBy<num>((entry) => entry.game.bestScore! * (isLowest ? 1 : -1));
      if (scores.firstOrNull case final best?) {
        bestScores.add((
          boardGame: game.boardGame,
          player: best.player,
          score: best.game.bestScoreFormatted!,
          plays: game.plays,
        ));
      }
    }
  }
}
