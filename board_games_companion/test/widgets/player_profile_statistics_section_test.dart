import 'package:board_games_companion/common/app_text.dart';
import 'package:board_games_companion/models/hive/board_game_details.dart';
import 'package:board_games_companion/models/hive/player.dart';
import 'package:board_games_companion/models/player_profile_statistics.dart';
import 'package:board_games_companion/widgets/player/player_profile_statistics_section.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  Future<void> pump(WidgetTester tester, PlayerProfileStatistics? statistics) async {
    tester.view
      ..physicalSize = const Size(360, 2400)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: SingleChildScrollView(
          child: PlayerProfileStatisticsSection(statistics: statistics),
        ),
      ),
    ));
  }

  group('GIVEN the statistics section of a player ', () {
    testWidgets('WHEN there are no plays THEN a hint is shown', (tester) async {
      await pump(tester, null);
      expect(find.text(AppText.playerStatsNoPlays), findsOneWidget);
    });

    testWidgets('WHEN there are plays THEN every section fits a phone screen', (tester) async {
      const record = HeadToHeadRecord(
        opponent: Player(id: 'ann', name: 'Ann with a really long family name to wrap'),
        wins: 12,
        losses: 10,
        ties: 1,
        sharedPlays: 25,
      );
      await pump(
        tester,
        PlayerProfileStatistics(
          totalPlays: 1234,
          totalPlaytimeInSeconds: 12 * Duration.secondsPerDay,
          differentGamesPlayed: 57,
          lastTimePlayed: DateTime.now().subtract(const Duration(days: 120)),
          competitiveRecord: const WinRecord(wins: 3, plays: 4),
          coopRecord: const WinRecord(wins: 1, plays: 2),
          games: const [
            PlayerGameStatistics(
              boardGame: BoardGameDetails(
                id: '1',
                name: 'A Game of Thrones: The Board Game (Second Edition)',
              ),
              totalPlays: 1,
              record: WinRecord(wins: 1, plays: 1),
            ),
          ],
          headToHeadRecords: const [record],
          playsPerMonth: [
            for (var month = 1; month <= 12; month++)
              PeriodPlays(start: DateTime(2026, month), plays: month - 1),
          ],
          playsPerYear: [PeriodPlays(start: DateTime(2026), plays: 66)],
          rival: record,
          nemesis: record,
          buddy: record,
        ),
      );

      expect(tester.takeException(), isNull);
      expect(find.text('75% won'), findsOneWidget);
      expect(find.text('3 out of 4'), findsOneWidget);
      expect(find.text('12 W - 10 L - 1 T'), findsNWidgets(4));
      expect(find.text('1 play'), findsOneWidget);
    });
  });
}
