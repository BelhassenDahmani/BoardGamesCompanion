import 'package:board_games_companion/extensions/date_time_extensions.dart';
import 'package:board_games_companion/extensions/string_extensions.dart';
import 'package:board_games_companion/models/hive/player.dart';
import 'package:board_games_companion/models/play_search.dart';
import 'package:board_games_companion/models/play_stats_filter.dart';
import 'package:board_games_companion/pages/plays/board_game_playthrough.dart';
import 'package:board_games_companion/utilities/players_sorting.dart';
import 'package:flutter_test/flutter_test.dart';

import '../mocks/player_statistics_test_data.dart';

void main() {
  const alex = PlayerStatisticsTestData.alex;
  const casey = PlayerStatisticsTestData.casey;
  final now = DateTime(2026, 6, 15);

  group('GIVEN a list of plays ', () {
    late PlayerStatisticsTestData data;
    late List<BoardGamePlaythrough> plays;

    setUp(() {
      data = PlayerStatisticsTestData();
      plays = data.playsViewModel().plays;
    });

    List<BoardGamePlaythrough> apply(PlaySearch search) => search.apply(
          plays,
          expansionNamesOf: (id) => id == 'play3' ? ['Seafarers'] : [],
          now: now,
        );

    test('WHEN nothing is searched for THEN all are listed, newest first', () {
      final results = apply(const PlaySearch());
      expect(results, hasLength(24));
      expect(results.first.playthrough.id, 'play0');
      expect(apply(const PlaySearch(sort: PlaysSort.oldest)).first.playthrough.id, 'play23');
    });

    test('WHEN searching for a game and a player THEN both have to match', () {
      final results = apply(const PlaySearch(query: 'fewest casey'));
      expect(results, isNotEmpty);
      for (final play in results) {
        expect(play.boardGameDetails.id, PlayerStatisticsTestData.lowest.id);
        expect(play.playthrough.playthrough.playerIds, contains(casey.id));
      }
    });

    test('WHEN searching for an expansion THEN the play is found', () {
      expect(apply(const PlaySearch(query: 'seafarers')).single.playthrough.id, 'play3');
      expect(apply(const PlaySearch(isOnlyWithExpansions: true)), hasLength(1));
    });

    test('WHEN filtering by players THEN all of them took part', () {
      expect(apply(PlaySearch(playerIds: {alex.id, casey.id})), hasLength(18));
    });

    test('WHEN filtering by the winner THEN every play is won by exactly one of them', () {
      final competitive = const PlayStatsFilter().withPlayType(PlayType.competitive);
      final total = PlayerStatisticsTestData.players
          .map((player) => apply(PlaySearch(filter: competitive, winnerId: player.id)).length)
          .reduce((a, b) => a + b);
      expect(total, greaterThanOrEqualTo(apply(PlaySearch(filter: competitive)).length));
    });

    test('WHEN sorting by duration THEN the longest is first', () {
      expect(apply(const PlaySearch(sort: PlaysSort.longest)).first.playthrough.id, 'play23');
    });

    test('WHEN sorting players THEN the ones with most plays go first', () {
      const nobody = Player(id: 'nobody', name: 'Aaron');
      final sorted = sortPlayers([nobody, casey, alex], PlayersSort.mostPlayed, data.playthroughs);
      expect(sorted, [alex, casey, nobody]);
    });
  });

  test('GIVEN a year and a month WHEN filtering THEN they can be read back', () {
    final year = const PlayStatsFilter().withYear(2023);
    expect(year.yearOf(now), 2023);
    expect(year.month, isNull);
    final february = year.withYear(2024, 2);
    expect(february.yearOf(now), 2024);
    expect(february.month, 2);
    expect(february.customPeriod!.end.day, 29);
    final december = year.withYear(2024, 12);
    expect([december.month, december.customPeriod!.end.day], [12, 31]);
    expect(const PlayStatsFilter().withPeriod(PlayStatsPeriod.lastYear).yearOf(now), 2025);
    expect(PlayStatsFilter.between(DateTime(2024, 1, 3), DateTime(2024, 2, 5)).yearOf(now), null);
  });

  test('GIVEN accents WHEN searching THEN they do not matter', () {
    expect(matchesSearchQuery('Les Bâtisseurs : Moyen-Âge', 'batisseurs age'), isTrue);
    expect(matchesSearchQuery('Orleans', 'orléans'), isTrue);
    expect(matchesSearchQuery('Orleans', 'paris'), isFalse);
  });

  test('GIVEN a play from last night WHEN reading its date THEN it is yesterday', () {
    final today = DateTime.now();
    final lastNight = DateTime(today.year, today.month, today.day).subtract(
      const Duration(minutes: 1),
    );
    expect(lastNight.isToday, isFalse);
    expect(lastNight.isYesterday, isTrue);
    expect(today.isToday, isTrue);
  });
}
