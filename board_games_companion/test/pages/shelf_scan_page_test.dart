import 'dart:io';

import 'package:board_games_companion/common/app_text.dart';
import 'package:board_games_companion/common/app_theme.dart';
import 'package:board_games_companion/models/hive/board_game_details.dart';
import 'package:board_games_companion/pages/shelf_scan/shelf_scan_page.dart';
import 'package:board_games_companion/widgets/player_statistics/player_statistics_row.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart';
import 'package:mocktail/mocktail.dart';

import '../mocks/app_fonts.dart';
import '../mocks/fake_shelf_server.dart';

class _MockImagePicker extends Mock implements ImagePicker {}

void main() {
  late FakeShelfServer server;
  late ImagePicker imagePicker;

  setUpAll(() async {
    await loadAppFonts();
    registerFallbackValue(const BoardGameDetails(id: '', name: ''));
  });

  setUp(() {
    server = FakeShelfServer();
    imagePicker = _MockImagePicker();
    when(() => imagePicker.pickMultiImage(
          maxWidth: any(named: 'maxWidth'),
          maxHeight: any(named: 'maxHeight'),
          imageQuality: any(named: 'imageQuality'),
        )).thenAnswer((_) async => [XFile(File('assets/icons/eagle.png').absolute.path)]);
    final store = server.data.boardGamesStore;
    when(() => store.addOrUpdateBoardGame(any())).thenAnswer((_) async {});
    when(() => store.refreshBoardGameDetails(any())).thenAnswer((_) async {});
  });

  /// Files and the reading of the photo need real time.
  Future<void> settle(WidgetTester tester, {int times = 30}) async {
    for (var i = 0; i < times; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 60)));
      await tester.pump(const Duration(milliseconds: 300));
    }
  }

  Future<void> pump(WidgetTester tester) async {
    tester.view
      ..physicalSize = const Size(360, 2400)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.theme,
      home: ShelfScanPage(
        reader: server.reader,
        comparer: server.comparer,
        ownersStore: server.ownersStore,
        imagePicker: imagePicker,
      ),
    ));
    await settle(tester);
  }

  int photoRequests() =>
      server.requests.where((request) => request.url.path.contains('generateContent')).length;

  testWidgets('GIVEN no key WHEN pasting one THEN photos can be picked', (tester) async {
    await pump(tester);
    expect(find.text(AppText.photosFromCamera), findsNothing);
    await tester.enterText(find.byType(TextField), 'wrong');
    await tester.tap(find.text(AppText.communitySave));
    // The message goes away after a few seconds
    await settle(tester, times: 8);
    expect(find.text(AppText.shelfErrorKey), findsOneWidget);
    await tester.enterText(find.byType(TextField), FakeShelfServer.key);
    await tester.tap(find.text(AppText.communitySave));
    await settle(tester);
    expect(find.text(AppText.photosFromCamera), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('GIVEN busy models WHEN reading a photo THEN the reason stays on the screen',
      (tester) async {
    await tester.runAsync(() => server.saveKeys());
    server.brokenModels.addAll({
      'gemini-3.5-flash': 503,
      'gemini-2.5-flash': 503,
      'gemini-3.5-flash-lite': 503,
    });
    await pump(tester);
    await tester.tap(find.text(AppText.photosFromGallery));
    await settle(tester);
    await tester.tap(find.text(AppText.shelfRead));
    await settle(tester, times: 80);
    expect(find.textContaining(AppText.shelfErrorBusy), findsOneWidget);
    // The photo is still there to try again
    expect(find.text(AppText.shelfRead), findsOneWidget);
    server.brokenModels.clear();
    await tester.tap(find.text(AppText.shelfRead));
    await settle(tester);
    expect(find.textContaining(AppText.shelfErrorBusy), findsNothing);
    expect(find.text('Add 2 games'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('GIVEN a photo WHEN reading it THEN the missing games can be added',
      (tester) async {
    await tester.runAsync(() => server.saveKeys());
    await pump(tester);
    await tester.tap(find.text(AppText.photosFromGallery));
    await settle(tester);
    await tester.tap(find.text(AppText.shelfRead));
    await settle(tester);
    // The one that isn't sure has to be ticked by the user
    expect(find.text('Add 2 games'), findsOneWidget);
    expect(find.text('Homemade Game'), findsOneWidget);
    expect(find.text('Unplayed'), findsOneWidget);

    await tester.tap(find.text(AppText.shelfOnlyUnsure));
    await settle(tester);
    expect(find.byType(Checkbox), findsOneWidget);
    await tester.tap(find.byType(Checkbox));
    await tester.tap(find.text(AppText.shelfOnlyUnsure));
    await settle(tester);

    // Another edition
    await tester.tap(find.text('The Castles of Burgundy'));
    await settle(tester);
    await tester.tap(find.widgetWithText(PlayerStatisticsRow, 'Castles of Burgundy').last);
    await settle(tester);

    // The right name
    await tester.tap(find.text('Homemade Game'));
    await settle(tester);
    await tester.enterText(find.byType(TextField).last, 'Unplayed');
    await tester.tap(find.text(AppText.ok));
    await settle(tester);
    expect(find.text('Homemade Game'), findsNothing);

    await tester.tap(find.text('Add 3 games'));
    await settle(tester);
    final added = verify(() => server.data.boardGamesStore.addOrUpdateBoardGame(captureAny()))
        .captured
        .cast<BoardGameDetails>();
    expect(added.map((game) => game.id), unorderedEquals(['10', '21', '30']));
    expect(find.text(AppText.shelfNothingMissing), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('GIVEN the shelf of a friend WHEN adding games THEN they are theirs',
      (tester) async {
    await tester.runAsync(() => server.saveKeys());
    await pump(tester);
    await tester.tap(find.text(AppText.photosFromGallery));
    await settle(tester);
    await tester.tap(find.text(AppText.shelfRead));
    await settle(tester);
    expect(find.text('Add 2 games'), findsOneWidget);

    // Without reading the photo again
    final numberOfPhotos = photoRequests();
    await tester.tap(find.text(AppText.shelfFriends));
    await settle(tester);
    await tester.tap(find.text(AppText.shelfPickFriend));
    await settle(tester);
    await tester.tap(find.text('Blake'));
    await settle(tester);
    expect(photoRequests(), numberOfPhotos);
    expect(find.textContaining('Not in the games of Blake'), findsWidgets);

    await tester.tap(find.textContaining(RegExp(r'^Add \d+ games$')));
    await settle(tester);
    final added = verify(() => server.data.boardGamesStore.addOrUpdateBoardGame(captureAny()))
        .captured
        .cast<BoardGameDetails>();
    expect(added, isNotEmpty);
    expect(added.every((game) => game.isFriends ?? false), isTrue);
    expect(tester.takeException(), isNull);
  });
}
