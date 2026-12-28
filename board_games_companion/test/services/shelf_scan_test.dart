import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:board_games_companion/common/app_text.dart';
import 'package:board_games_companion/models/hive/board_game_details.dart';
import 'package:board_games_companion/models/shelf_scan.dart';
import 'package:board_games_companion/services/shelf_reader.dart';
import 'package:board_games_companion/utilities/shelf_photo_cutter.dart';
import 'package:board_games_companion/utilities/title_matcher.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as image;
import 'package:mocktail/mocktail.dart';

import '../mocks/fake_shelf_server.dart';

void main() {
  late FakeShelfServer server;

  setUpAll(() => registerFallbackValue(const BoardGameDetails(id: '', name: '')));
  setUp(() => server = FakeShelfServer());

  Uint8List photo(int width, int height) =>
      image.encodeJpg(image.Image(width: width, height: height));
  Matcher throwsMessage(String message) =>
      throwsA(isA<ShelfReaderException>().having((e) => e.message, 'message', message));

  group('photo', () {
    test('GIVEN a large photo WHEN cutting it THEN the parts overlap and have no place', () {
      final original = image.Image(width: 3000, height: 4000)
        ..exif.gpsIfd['GPSLatitudeRef'] = 'N'
        ..exif.imageIfd.orientation = 1;
      final parts = cutShelfPhoto(image.encodeJpg(original)).map(image.decodeJpg).toList();
      expect(parts, hasLength(7));
      expect(parts.first!.height, 1600);
      // Larger than the same part of the whole photo
      expect(parts[1]!.width, greaterThan(1100));
      expect(parts[1]!.height, lessThanOrEqualTo(1600));
      expect(parts.every((part) => part!.exif.gpsIfd.isEmpty), isTrue);
    });

    test('GIVEN a small or a broken photo WHEN cutting it THEN it stays as it is', () {
      expect(cutShelfPhoto(photo(800, 600)), hasLength(1));
      expect(cutShelfPhoto(Uint8List.fromList([1, 2, 3])), isEmpty);
      expect(cutShelfPhoto(Uint8List(0)), isEmpty);
    });
  });

  group('titles', () {
    test('GIVEN other spellings WHEN comparing THEN they are the same', () {
      expect(simplifyTitle("The Wonderland's War!"), simplifyTitle('Wonderland’s  war'));
      expect(simplifyTitle('Café & Thé'), 'cafe and the');
      expect(simplifyTitle('الحكاية'), isNotEmpty);
      expect(titleWithoutSubtitle('Eclipse: Second Dawn'), 'Eclipse');
      expect(titleWithoutSubtitle('Azul'), isNull);
      expect(isSameOrLongerTitle('Brass', 'Brass: Birmingham'), isTrue);
      expect(isSameOrLongerTitle('Root', 'Roots of Mali'), isFalse);
    });

    test('GIVEN an answer that stops too early WHEN reading it THEN the complete ones count', () {
      final titles = parseShelfTitles(
        'Here: [{"title": "Azul"}, {"title": "azul!", "sure": true}, {"title": 3}, '
        '{"title": "Root", "sure": false}, {"title": "Bra',
      );
      expect(titles.map((title) => title.name), ['Azul', 'Root']);
      expect(titles.last.isSure, isFalse);
    });

    test('GIVEN all kinds of models WHEN sorting THEN the newest free one comes first', () {
      expect(
        sortShelfModels([
          'gemini-2.5-flash',
          'gemini-3.10-flash-lite',
          'gemini-3.8-flash',
          'gemini-3.10-flash',
          'gemini-3-flash-preview',
          'gemini-3.1-flash-image',
          'gemini-3.1-pro',
        ]),
        ['gemini-3.10-flash', 'gemini-3.8-flash', 'gemini-2.5-flash', 'gemini-3.10-flash-lite'],
      );
    });
  });

  group('reader', () {
    test('GIVEN a key WHEN saving it THEN only a right one is kept, outside of the backups',
        () async {
      await expectLater(server.reader.saveKey('wrong'), throwsMessage(AppText.shelfErrorKey));
      expect(server.reader.hasKey, isFalse);
      await server.reader.saveKey(' ${FakeShelfServer.key} ');
      expect(server.reader.hasKey, isTrue);
      expect(File('${server.fileService.directory.path}/gemini_key.txt').existsSync(), isTrue);
      final reader = ShelfReader(server.fileService);
      await reader.load();
      expect(reader.hasKey, isTrue);
      await reader.saveKey('');
      expect(reader.hasKey, isFalse);
    });

    test('GIVEN a model at its limit WHEN reading THEN the next one is asked', () async {
      await server.saveKeys();
      server.brokenModels['gemini-3.5-flash'] = 429;
      final titles = await server.reader.readPictures([photo(10, 10), photo(10, 10)]);
      expect(titles, hasLength(FakeShelfServer.games.length));
      expect(titles.map((title) => title.name), isNot(contains('Nothing')));
      final request = server.requests.last;
      expect(request.url.path, '/v1beta/models/gemini-2.5-flash:generateContent');
      expect(request.url.toString(), isNot(contains(FakeShelfServer.key)));
      final body = jsonDecode(request.body) as Map<String, dynamic>;
      final content = (body['contents'] as List<dynamic>).single as Map<String, dynamic>;
      expect(content['parts'], hasLength(3));

      server.brokenModels.addAll({'gemini-2.5-flash': 429, 'gemini-3.5-flash-lite': 429});
      await expectLater(
        server.reader.readPictures([photo(10, 10)]),
        throwsMessage('${AppText.shelfErrorLimit} (gemini-3.5-flash-lite: 429)'),
      );
    });

    testWidgets('GIVEN a model that never answers WHEN reading THEN another one does',
        (tester) async {
      await tester.runAsync(() => server.saveKeys());
      server.silentModels.add('gemini-3.5-flash');
      List<ShelfTitle>? titles;
      unawaited(server.reader.readPictures([photo(10, 10)]).then((answer) => titles = answer));
      await tester.pump(const Duration(seconds: 30));
      expect(titles, isNull);
      await tester.pump(const Duration(seconds: 15));
      await tester.pump();
      expect(titles, hasLength(FakeShelfServer.games.length));
      await tester.pump(const Duration(minutes: 4));
    });

    testWidgets('GIVEN only silent models WHEN reading THEN it ends with a message',
        (tester) async {
      await tester.runAsync(() => server.saveKeys());
      server.silentModels
          .addAll(['gemini-3.5-flash', 'gemini-2.5-flash', 'gemini-3.5-flash-lite']);
      Object? error;
      unawaited(
        server.reader.readPictures([photo(10, 10)]).then<void>((_) {}, onError: (Object e) {
          error = e;
        }),
      );
      await tester.pump(const Duration(minutes: 4));
      await tester.pump(const Duration(minutes: 4));
      expect('$error', contains(AppText.shelfErrorBusy));
    });
  });

  group('comparer', () {
    List<ShelfTitle> titles() => parseShelfTitles(jsonEncode(FakeShelfServer.games));

    test('GIVEN a shelf WHEN comparing THEN only the games that are missing are offered',
        () async {
      await server.saveKeys();
      server.numberOfBusyAnswers = 2;
      final progress = <int>[];
      final comparison = await server.comparer.compare(
        titles(),
        onProgress: (done, total) => progress.add(done),
      );
      expect(comparison.problem, isNull);
      expect(comparison.ownedNames, ['Unplayed']);
      expect(comparison.unknown.map((title) => title.name), ['Homemade Game']);
      expect(comparison.missing.map((match) => match.game!.id), ['10', '20', '30']);
      expect(comparison.missing.map((match) => match.title.isSure), [true, true, false]);
      expect(comparison.missing.first.candidates, hasLength(2));
      expect(progress, [0, 1, 2, 3]);
    });

    test('GIVEN no BGG token WHEN comparing THEN the names are still shown', () async {
      final comparison = await server.comparer.compare(titles());
      expect(comparison.problem, AppText.bggSyncTokenMissing);
      expect(comparison.ownedNames, ['Unplayed']);
      expect(comparison.missing, isEmpty);
      expect(comparison.unknown, hasLength(4));
    });

    test('GIVEN missing games WHEN adding them THEN they are owned', () async {
      await server.saveKeys();
      final store = server.data.boardGamesStore;
      when(() => store.addOrUpdateBoardGame(any())).thenAnswer((_) async {});
      when(() => store.refreshBoardGameDetails(any())).thenAnswer((_) async {});
      final comparison = await server.comparer.compare(titles());
      final numberOfAdded = await server.comparer
          .add([for (final match in comparison.missing) match.game!]);
      expect(numberOfAdded, 3);
      final added = verify(() => store.addOrUpdateBoardGame(captureAny()))
          .captured
          .cast<BoardGameDetails>();
      expect(added.map((game) => game.name),
          ['Brass: Birmingham', 'The Castles of Burgundy', 'Eclipse']);
      expect(added.every((game) => game.isOwned ?? false), isTrue);
      verify(() => store.refreshBoardGameDetails(any())).called(3);
    });
  });
}
