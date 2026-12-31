import 'package:board_games_companion/pages/edit_playthrough/edit_playthrough_page.dart';
import 'package:board_games_companion/models/hive/playthrough.dart';
import 'package:board_games_companion/models/playthroughs/playthrough_details.dart';
import 'package:board_games_companion/pages/finger_picker/finger_picker_page.dart';
import 'package:board_games_companion/pages/playthroughs/move_game_section.dart';
import 'package:board_games_companion/models/hive/player.dart';
import 'package:board_games_companion/models/player_score.dart';
import 'package:board_games_companion/models/playthroughs/playthrough_players_selection_result.dart';
import 'package:board_games_companion/pages/player/player_page.dart';
import 'package:board_games_companion/pages/playthroughs/playthrough_players_selection_page.dart';
import 'package:board_games_companion/widgets/common/bgc_checkbox.dart';
import 'package:mobx/mobx.dart' show ObservableList;
import 'package:mocktail/mocktail.dart';
import 'package:board_games_companion/common/app_icons.dart';
import 'package:board_games_companion/common/app_text.dart';
import 'package:board_games_companion/common/app_theme.dart';
import 'package:board_games_companion/injectable.dart';
import 'package:board_games_companion/models/hive/board_game_details.dart';
import 'package:board_games_companion/models/play_pause.dart';
import 'package:board_games_companion/pages/playthroughs/pick_game_page.dart';
import 'package:board_games_companion/stores/player_extras_store.dart';
import 'package:board_games_companion/widgets/playthrough/expansions_selector.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:numberpicker/numberpicker.dart';

import '../mocks/app_fonts.dart';
import '../mocks/play_test_data.dart';
import '../mocks/temporary_file_service.dart';

void main() {
  late PlayTestData data;

  setUpAll(() => loadAppFonts());
  setUp(() => data = PlayTestData());
  tearDownAll(() => getIt.reset());

  /// Pauses are kept in a real file, which needs real time.
  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 30; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 40)));
      await tester.pump(const Duration(milliseconds: 60));
    }
  }

  Future<void> pump(WidgetTester tester, Widget page, {double width = 360}) async {
    tester.view
      ..physicalSize = Size(width, 900)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.theme,
      home: page,
      onGenerateRoute: (settings) => switch (settings.name) {
        PlahtyroughPlayersSelectionPage.pageRoute =>
          MaterialPageRoute<PlaythroughPlayersSelectionResult?>(
            settings: settings,
            builder: (_) => data.playersPage(settings.arguments! as List<Player>),
          ),
        // Creating a player
        PlayerPage.pageRoute => MaterialPageRoute<dynamic>(
            settings: settings,
            builder: (_) {
              when(() => data.playersStore.players).thenReturn(
                ObservableList.of([...PlayTestData.players, const Player(id: 'new', name: 'Newbie')]),
              );
              return const Scaffold(body: BackButton());
            },
          ),
        EditPlaythroughPage.pageRoute => MaterialPageRoute<dynamic>(
            settings: settings,
            builder: (_) => const SizedBox(),
          ),
        _ => null,
      },
    ));
    await settle(tester);
  }

  test('GIVEN pauses WHEN playing on THEN they do not count', () async {
    final start = DateTime.utc(2026, 1, 1, 20);
    DateTime after(int minutes) => start.add(Duration(minutes: minutes));
    var pause = const PlayPause().toggledAt(after(10));
    expect(pause.isPaused, isTrue);
    expect(pause.playtime(start, after(50)), const Duration(minutes: 10));

    // The app is closed during the pause
    final fileService = TemporaryFileService();
    await PlayerExtrasStore(fileService).setPlayPause('play', pause);
    final restored = PlayerExtrasStore(fileService);
    await restored.load();
    pause = restored.playPauses['play']!.toggledAt(after(40));
    expect(pause.isPaused, isFalse);
    expect(pause.playtime(start, after(45)), const Duration(minutes: 15));
    expect(
      pause.toggledAt(after(45)).toggledAt(after(60)).playtime(start, after(61)),
      const Duration(minutes: 16),
    );
  });

  testWidgets('GIVEN a running play WHEN pausing and stopping THEN only the playtime is kept',
      (tester) async {
    await pump(tester, data.playPage(const Duration(hours: 1, minutes: 2)));
    expect(find.textContaining(RegExp(r'^1:02:\d\d$')), findsOneWidget);
    await tester.tap(find.text(AppText.playPause));
    await settle(tester);
    expect(find.text(AppText.playPaused), findsOneWidget);
    expect(find.text(AppText.playResume), findsOneWidget);
    expect(data.data.extrasStore.playPauses[PlayTestData.playId]!.isPaused, isTrue);

    // As if the pause had started half an hour ago
    await tester.runAsync(() => data.data.extrasStore.setPlayPause(
          PlayTestData.playId,
          PlayPause(since: DateTime.now().subtract(const Duration(minutes: 30))),
        ));
    await settle(tester);
    expect(find.textContaining(RegExp(r'^0:32:\d\d$')), findsOneWidget);

    await tester.tap(find.text(AppText.playFinish));
    await settle(tester);
    expect(data.saved!.duration.inMinutes, 32);
    expect(data.data.extrasStore.playPauses, isEmpty);
    expect(find.text(AppText.playPause), findsNothing);
    expect(find.text(AppText.playFinish), findsNothing);
    expect(find.text('32 min'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('GIVEN a play WHEN opening the menu THEN expansions can be added', (tester) async {
    await pump(tester, data.playPage(const Duration(minutes: 5)), width: 320);
    expect(find.byType(ExpansionsSelector), findsNothing);
    // Sideways, on a narrow phone
    await tester.ensureVisible(find.text('Sami').first);
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(find.text('Sami').first);
    await settle(tester);
    expect(data.data.extrasStore.firstPlayerIds[PlayTestData.playId], 'sami');
    await tester.tap(find.byIcon(AppIcons.menu));
    await settle(tester);
    await tester.tap(find.text(AppText.expansionsAdd));
    await settle(tester);
    await tester.tap(find.text('Settlers: Seafarers'));
    await settle(tester);
    expect(data.data.expansionsService.expansionIds(PlayTestData.playId), {'2'});
    await tester.tap(find.text(AppText.ok));
    await settle(tester);
    expect(find.byType(ExpansionsSelector), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('GIVEN a finished play WHEN tapping its duration THEN it can be changed',
      (tester) async {
    await pump(tester, data.playPage(const Duration(hours: 1, minutes: 5), hasEnded: true));
    await tester.tap(find.text('1 h 05 min'));
    await settle(tester);
    expect(find.byType(NumberPicker), findsNWidgets(2));
    await tester.tap(find.text(AppText.cancel));
    await settle(tester);
    expect(find.text('1 h 05 min'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('GIVEN players WHEN logging THEN they sit at the table', (tester) async {
    await pump(tester, data.logPage(), width: 320);
    // At the table, and below to say who starts
    expect(find.text('NYX'), findsNWidgets(2));
    expect(find.text('Players: 3 of 5'), findsOneWidget);
    expect(find.text(AppText.logGameStart), findsOneWidget);
    await tester.tap(find.text(AppText.playthroughsLogTimelineInThePastName));
    await settle(tester);
    expect(find.text(AppText.playthroughsLogGameSubmitButtonText), findsOneWidget);
    expect(find.text(AppText.logGameSetDuration), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('GIVEN players at the table WHEN changing one THEN the others stay with their scores',
      (tester) async {
    await pump(tester, data.logPage(players: PlayTestData.players.take(2).toList()));
    PlayerScore scoreOf(String id) => data.logViewModel.playersState.maybeWhen(
          playersSelected: (_, playerScores) => playerScores[id]!,
          orElse: () => throw StateError('Nobody is selected'),
        );
    data.logViewModel.updatePlayerScore(scoreOf('awa'), 42);
    await settle(tester);

    await tester.tap(find.text(AppText.logGameChangePlayers));
    await settle(tester);
    final checkboxes = tester.widgetList<BgcCheckbox>(find.byType(BgcCheckbox));
    expect(checkboxes.map((checkbox) => checkbox.isChecked), [true, true, false]);
    await tester.tap(find.byType(BgcCheckbox).at(1));
    await tester.tap(find.byType(BgcCheckbox).at(2));
    await settle(tester);
    await tester.tap(find.byIcon(AppIcons.check));
    await settle(tester);
    expect(find.text('Awakarma'), findsNWidgets(2));
    expect(find.text('Sami'), findsNWidgets(2));
    expect(find.text('NYX'), findsNothing);
    expect(scoreOf('awa').score.score, 42);

    await tester.tap(find.text(AppText.logGameNewPlayer));
    await settle(tester);
    await tester.tap(find.byType(BackButton));
    await settle(tester);
    for (final name in ['Awakarma', 'Sami', 'Newbie']) {
      expect(find.text(name), findsNWidgets(2));
    }
    expect(scoreOf('awa').score.score, 42);
    expect(tester.takeException(), isNull);
  });

  testWidgets('GIVEN no players yet WHEN logging THEN picking them comes first', (tester) async {
    await pump(tester, data.logPage(players: const []));
    expect(find.text(AppText.logGamePickPlayers), findsOneWidget);
    expect(find.text(AppText.logGameTableHint), findsOneWidget);
    expect(find.text(AppText.logGameStart), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('GIVEN games WHEN picking one to log THEN expansions only show up when searched',
      (tester) async {
    BoardGameDetails? picked;
    await pump(
      tester,
      Builder(
        builder: (context) => TextButton(
          onPressed: () async => picked = await Navigator.push<BoardGameDetails>(
            context,
            MaterialPageRoute<BoardGameDetails>(
              builder: (_) => PickGamePage(
                boardGamesStore: data.data.boardGamesStore,
                playthroughsStore: data.data.playthroughsStore,
              ),
            ),
          ),
          child: const Text('open'),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await settle(tester);
    expect(find.text('Settlers'), findsOneWidget);
    expect(find.text('Another'), findsOneWidget);
    expect(find.text('Settlers: Seafarers'), findsNothing);
    await tester.enterText(find.byType(TextField), 'sea');
    await settle(tester);
    expect(find.text('Settlers: Seafarers'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'another');
    await settle(tester);
    await tester.tap(find.text('Another'));
    await settle(tester);
    expect(picked?.id, '5');
    expect(tester.takeException(), isNull);
  });

  testWidgets('GIVEN a new edition WHEN moving everything to it THEN the plays are there',
      (tester) async {
    await pump(
      tester,
      Scaffold(
        body: MoveGameSection(
          boardGameId: '1',
          boardGamesStore: data.data.boardGamesStore,
          playthroughsStore: data.data.playthroughsStore,
          expansionsService: data.data.expansionsService,
        ),
      ),
    );
    await tester.tap(find.text(AppText.moveGameTitle));
    await settle(tester);
    expect(find.text(AppText.moveGamePick), findsOneWidget);
    expect(find.text('Settlers'), findsNothing);
    await tester.tap(find.text('Another'));
    await settle(tester);
    expect(find.text(AppText.moveGamePlays), findsOneWidget);
    await tester.tap(find.text(AppText.moveGameAll));
    await settle(tester);
    expect(find.textContaining('moved to Another'), findsOneWidget);
    expect(data.data.expansionsService.separatePlays('5'), hasLength(1));
    expect(data.data.boardGames['1']!.isOwned, isFalse);
    expect(tester.takeException(), isNull);
  });

  testWidgets('GIVEN players WHEN drawing who starts THEN the new play knows it', (tester) async {
    await pump(tester, data.logPage());
    await tester.tap(find.text(AppText.fingerPickerTitle));
    await settle(tester);
    expect(find.byType(FingerPickerPage), findsOneWidget);
    // Only one finger is drawn, so there is nothing to choose
    expect(find.text(AppText.fingerPickerOrder), findsNothing);
    expect(find.text(AppText.fingerPickerWho).hitTestable(), findsNothing);
    final fingers = [
      await tester.startGesture(const Offset(90, 200), pointer: 20),
      await tester.startGesture(const Offset(250, 300), pointer: 21),
    ];
    await tester.pump(FingerPickerPage.holdDuration);
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text(AppText.fingerPickerWho).hitTestable(), findsOneWidget);
    for (final finger in fingers) {
      await finger.up();
    }
    await tester.tap(find.text('Sami'));
    await settle(tester);
    expect(find.byType(FingerPickerPage), findsNothing);

    registerFallbackValue(DateTime(2020));
    when(() => data.detailsStore.createPlaythrough(any(), any(), any(), any(), any(),
        notes: any(named: 'notes'))).thenAnswer((_) async => PlaythroughDetails(
          playthrough: Playthrough(
            id: 'new',
            boardGameId: '1',
            playerIds: const ['awa', 'nyx', 'sami'],
            scoreIds: const [],
            startDate: DateTime.now(),
          ),
          playerScores: const [],
        ));
    await tester.tap(find.text(AppText.logGameStart));
    await settle(tester);
    expect(data.data.extrasStore.firstPlayerIds['new'], 'sami');
    expect(tester.takeException(), isNull);
  });

  testWidgets('GIVEN scores for everybody WHEN leaving a paused play THEN it can be finished',
      (tester) async {
    final page = data.playPage(const Duration(minutes: 39));
    await pump(tester, page);
    await tester.tap(find.text(AppText.playPause));
    await settle(tester);
    for (final (index, player) in PlayTestData.players.indexed) {
      page.viewModel.updatePlayerScore(player.id, index + 1);
    }
    await settle(tester);
    await tester.tap(find.byIcon(AppIcons.close).first);
    await settle(tester);
    expect(find.text(AppText.playFinishQuestion), findsOneWidget);
    await tester.tap(find.text(AppText.playFinishYes));
    await settle(tester);
    expect(data.saved!.playthoughEnded, isTrue);
    expect(data.saved!.duration.inMinutes, 39);
    expect(data.data.extrasStore.playPauses, isEmpty);
  });
}
