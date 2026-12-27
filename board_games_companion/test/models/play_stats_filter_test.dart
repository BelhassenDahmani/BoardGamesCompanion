import 'package:board_games_companion/models/hive/playthrough.dart';
import 'package:board_games_companion/models/play_stats_filter.dart';
import 'package:flutter_test/flutter_test.dart';

import '../mocks/player_statistics_test_data.dart';

void main() {
  final now = DateTime(2026, 12, 27, 13);

  Playthrough play(DateTime startDate, {int players = 2}) => Playthrough(
        id: '1',
        boardGameId: 'highest',
        playerIds: List.generate(players, (index) => '$index'),
        scoreIds: const [],
        startDate: startDate,
      );

  bool matches(PlayStatsFilter filter, Playthrough playthrough) =>
      filter.matches(playthrough, PlayerStatisticsTestData.highest, now);

  group('GIVEN a filter of plays ', () {
    test('WHEN dates are picked THEN both the first and the last day are included', () {
      final filter = PlayStatsFilter.between(DateTime(2026, 11), DateTime(2026, 11, 30));
      expect(matches(filter, play(DateTime(2026, 10, 31, 23, 59))), isFalse);
      expect(matches(filter, play(DateTime(2026, 11))), isTrue);
      expect(matches(filter, play(DateTime(2026, 11, 30, 23, 59))), isTrue);
      expect(matches(filter, play(DateTime(2026, 12))), isFalse);
    });

    test('WHEN filtering by period THEN other years are left out', () {
      const thisYear = PlayStatsFilter(period: PlayStatsPeriod.thisYear);
      const lastYear = PlayStatsFilter(period: PlayStatsPeriod.lastYear);
      expect(matches(thisYear, play(DateTime(2026))), isTrue);
      expect(matches(thisYear, play(DateTime(2025, 12, 31))), isFalse);
      expect(matches(lastYear, play(DateTime(2025, 12, 31))), isTrue);
    });

    test('WHEN filtering by 5 players THEN bigger tables are included', () {
      const filter = PlayStatsFilter(numberOfPlayers: PlayStatsFilter.maxNumberOfPlayers);
      expect(matches(filter, play(now, players: 4)), isFalse);
      expect(matches(filter, play(now, players: 7)), isTrue);
    });

    test('WHEN filtering by type THEN co-op games are told apart', () {
      const coop = PlayStatsFilter(playType: PlayType.coop);
      const competitive = PlayStatsFilter(playType: PlayType.competitive);
      expect(matches(coop, play(now)), isFalse);
      expect(matches(competitive, play(now)), isTrue);
      expect(coop.matches(play(now), PlayerStatisticsTestData.coop, now), isTrue);
    });
  });
}
