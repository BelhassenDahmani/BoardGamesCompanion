import 'dart:async';
import 'dart:convert';

import 'package:board_games_companion/stores/game_owners_store.dart';
import 'package:board_games_companion/stores/community_store.dart';
import 'package:board_games_companion/services/community_client.dart';
import 'package:board_games_companion/services/bgg_token_service.dart';
import 'package:board_games_companion/services/board_games_search_service.dart';
import 'package:board_games_companion/services/environment_service.dart';
import 'package:board_games_companion/services/shelf_comparer.dart';
import 'package:board_games_companion/services/shelf_reader.dart';
import 'package:http/http.dart';
import 'package:http/testing.dart';

import 'player_statistics_test_data.dart';
import 'temporary_file_service.dart';

/// Answers like Gemini and BGG, for one shelf of games.
class FakeShelfServer {
  FakeShelfServer() {
    data.ownAllGames();
    tokenService = BggTokenService(fileService);
    reader = ShelfReader(fileService)..webClient = MockClient(_gemini);
    comparer = ShelfComparer(
      BoardGamesSearchService(EnvironmentService(), tokenService)
        ..pause = Duration.zero
        ..webClient = MockClient(_bgg),
      data.boardGamesStore,
      tokenService,
    );
  }

  static const key = 'right-key';

  /// Nobody is signed in here.
  late final ownersStore = GameOwnersStore(
    data.extrasStore,
    data.playersStore,
    CommunityStore(CommunityClient(fileService), data.boardGamesStore, data.extrasStore),
  );
  final fileService = TemporaryFileService();
  final data = PlayerStatisticsTestData();
  final List<Request> requests = [];
  late final BggTokenService tokenService;
  late final ShelfReader reader;
  late final ShelfComparer comparer;

  /// Status codes of the models that don't work.
  final Map<String, int> brokenModels = {};

  /// Models that never answer.
  final Set<String> silentModels = {};

  /// How often BGG asks to slow down first.
  int numberOfBusyAnswers = 0;

  static const games = [
    {'title': 'UNPLAYED', 'sure': true},
    {'title': 'Brass: Birmingham', 'sure': true},
    {'title': 'Castles of Burgundy', 'sure': true},
    {'title': 'Eclipse: Third Dawn', 'sure': true},
    {'title': 'Homemade Game', 'sure': false},
  ];

  /// By id: name, year, rank and whether it is an expansion.
  static const _bggGames = {
    '10': ('Brass: Birmingham', 2018, 1, false),
    '11': ('Brass: Birmingham – Promo', 2019, 0, true),
    '20': ('The Castles of Burgundy', 2011, 20, false),
    '21': ('Castles of Burgundy', 2019, 90, false),
    '30': ('Eclipse', 2011, 50, false),
  };

  Future<void> saveKeys() async {
    await reader.saveKey(key);
    await tokenService.save('token');
  }

  Future<Response> _gemini(Request request) async {
    requests.add(request);
    if (request.headers['x-goog-api-key'] != key) {
      return Response(
        jsonEncode({
          'error': {'code': 400, 'message': 'API key not valid.', 'status': 'INVALID_ARGUMENT'},
        }),
        400,
      );
    }
    if (request.method == 'GET') {
      return Response(
        jsonEncode({
          'models': [
            for (final name in ['gemini-2.5-flash', 'gemini-3.5-flash', 'gemini-3.5-flash-lite'])
              {'name': 'models/$name'},
          ],
        }),
        200,
      );
    }

    final model = request.url.pathSegments.last.split(':').first;
    if (silentModels.contains(model)) {
      return Completer<Response>().future;
    }
    final status = brokenModels[model];
    if (status != null) {
      return Response('{}', status);
    }

    return Response(
      jsonEncode({
        'candidates': [
          {
            'content': {
              'parts': [
                {'text': 'I look at {"title": "Nothing"}', 'thought': true},
                {'text': '```json\n${jsonEncode(games)}\n```'},
              ],
            },
          },
        ],
      }),
      200,
      headers: {'content-type': 'application/json; charset=utf-8'},
    );
  }

  Future<Response> _bgg(Request request) async {
    requests.add(request);
    if (numberOfBusyAnswers > 0) {
      numberOfBusyAnswers--;
      return Response('', 429);
    }

    final query = request.url.queryParameters['query']?.toLowerCase();
    final ids = request.url.queryParameters['id']?.split(',') ??
        [
          for (final game in _bggGames.entries)
            if (game.value.$1.toLowerCase().contains(query!)) game.key,
        ];
    final items = [
      for (final id in ids)
        if (_bggGames[id] case (final name, final year, final rank, final isExpansion))
          '<item type="${isExpansion ? 'boardgameexpansion' : 'boardgame'}" id="$id">'
              '<name type="primary" value="$name"/><yearpublished value="$year"/>'
              '<statistics><ratings><ranks>'
              '<rank name="boardgame" value="${rank == 0 ? 'Not Ranked' : rank}"/>'
              '</ranks></ratings></statistics></item>',
    ];
    return Response(
      '<?xml version="1.0" encoding="utf-8"?><items>${items.join()}</items>',
      200,
      headers: {'content-type': 'text/xml; charset=utf-8'},
    );
  }
}
