import 'dart:io';

import 'package:board_games_companion/common/app_text.dart';
import 'package:board_games_companion/services/bgg_sync_service.dart';
import 'package:board_games_companion/services/bgg_token_service.dart';
import 'package:board_games_companion/services/board_games_search_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart';
import 'package:http/testing.dart';
import 'package:xml/xml.dart';

import '../mocks/bgg_test_data.dart';
import '../mocks/temporary_file_service.dart';

void main() {
  BggSyncService createService(Future<Response> Function(Request request) handler) =>
      BggSyncService(FakeBggTokenService())
        ..delayBetweenRequests = Duration.zero
        ..client = MockClient(handler);

  Matcher throwsMessage(String message) =>
      throwsA(isA<BggSyncException>().having((e) => e.message, 'message', message));

  group('GIVEN plays on BGG ', () {
    test('WHEN reading them THEN players, scores and winners are kept', () async {
      final plays = await bggSyncService(friendPlaysXml).fetchPlays('blake_bgg');
      expect(plays.length, 3);
      expect(plays.first.boardGameId, '224517');
      expect(plays.first.date, DateTime(2020, 5, 1, 12));
      expect(plays.first.players.last.username, 'alex_bgg');
      expect(plays.first.players.last.score, 131);
      expect(plays.first.players.last.isWinner, isTrue);
      expect(plays[1].quantity, 2);
      expect(plays[1].players.last.username, isNull);
    });

    test('WHEN there are more than 100 plays THEN all pages are read', () async {
      final pages = <String>[];
      final service = createService((request) async {
        final page = int.parse(request.url.queryParameters['page']!);
        pages.add('$page');
        expect(request.headers['authorization'], 'Bearer test');
        final plays = [
          for (var id = (page - 1) * 100; id < (page == 3 ? 250 : page * 100); id++)
            '<play id="$id" date="2020-01-01"><item name="A" objectid="1"/></play>',
        ].join();
        return Response('<plays total="250">$plays</plays>', 200);
      });
      expect((await service.fetchPlays('someone')).length, 250);
      expect(pages, ['1', '2', '3']);
    });

    test('WHEN BGG is still preparing the answer THEN it is asked again', () async {
      var requests = 0;
      final service = createService((_) async => ++requests < 3
          ? Response('', 202)
          : Response('<items><item objectid="7"/><item objectid="9"/></items>', 200));
      expect(await service.fetchOwnedGameIds('someone'), {'7', '9'});
    });

    test('WHEN something is wrong THEN the user is told what', () async {
      expect(
        createService((_) async => Response('', 401)).fetchPlays('someone'),
        throwsMessage(AppText.bggSyncTokenRefused),
      );
      expect(
        createService((_) async => Response('<div class="error"/>', 200)).fetchPlays('nobody'),
        throwsMessage(AppText.bggSyncUserNotFound),
      );
      expect(
        createService((_) async => throw const SocketException('')).fetchPlays('someone'),
        throwsMessage(AppText.bggSyncNoConnection),
      );
      expect(
        BggSyncService(BggTokenService(TemporaryFileService())).fetchPlays('someone'),
        throwsMessage(AppText.bggSyncTokenMissing),
      );
    });
  });

  test('GIVEN a token WHEN it is saved THEN it is loaded again and can be removed', () async {
    final fileService = TemporaryFileService();
    await BggTokenService(fileService).save(' secret \n');
    final tokenService = BggTokenService(fileService);
    await tokenService.load();
    expect(tokenService.headers, {'authorization': 'Bearer secret'});
    await tokenService.save('');
    expect(tokenService.headers, isEmpty);
    expect(tokenService.hasToken, isFalse);
  });

  test('GIVEN search results WHEN sorting them THEN the closest names go first', () {
    final document = XmlDocument.parse('''
<items total="4">
  <item type="boardgame" id="1"><name type="primary" value="Great Azul"/></item>
  <item type="boardgame" id="2"><name type="primary" value="Azul: Summer"/></item>
  <item type="boardgame" id="3"><name type="alternate" value="Azul"/></item>
  <item type="boardgame" id="1"><name type="alternate" value="Other"/></item>
</items>''');
    expect(sortBggSearchResults(document, ' azul '), ['3', '2', '1']);
  });
}
