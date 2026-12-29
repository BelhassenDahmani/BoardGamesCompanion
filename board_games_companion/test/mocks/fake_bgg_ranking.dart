import 'dart:async';

import 'package:board_games_companion/common/bgg_best_games.dart';
import 'package:board_games_companion/models/hive/board_game_details.dart';
import 'package:board_games_companion/pages/hot_board_games/hot_board_games_view_model.dart';
import 'package:board_games_companion/services/board_games_search_service.dart';
import 'package:board_games_companion/services/environment_service.dart';
import 'package:board_games_companion/stores/bgg_ranking_store.dart';
import 'package:http/http.dart';
import 'package:http/testing.dart';
import 'package:mocktail/mocktail.dart';

import 'analytics_service_mock.dart';
import 'bgg_test_data.dart';
import 'board_games_geek_service_mock.dart';
import 'player_statistics_test_data.dart';
import 'temporary_file_service.dart';

/// Answers like BGG about the best games. One of them is too new for the app to know.
class FakeBggRanking {
  FakeBggRanking() {
    data.ownAllGames();
    when(() => _geekService.getHot(retryCount: any(named: 'retryCount'))).thenAnswer(
      (_) async => [
        const BoardGameDetails(id: newGameId, name: 'Brand New', rank: 1, yearPublished: 2026),
        const BoardGameDetails(id: 'unranked', name: 'Not Ranked Yet', rank: 2),
      ],
    );
    registerFallbackValue(const BoardGameDetails(id: '', name: ''));
    when(() => data.boardGamesStore.addOrUpdateBoardGame(any())).thenAnswer((_) async {});
  }

  static const newGameId = 'new';
  static const _rankOfNewGame = 5;

  final data = PlayerStatisticsTestData();
  final fileService = TemporaryFileService();
  final _geekService = MockBoardGamesGeekService();
  final List<List<String>> requests = [];
  bool isBroken = false;

  /// Whether it stops answering in the middle.
  bool isSlow = false;

  /// The game that has just come among the best.
  String idOfNewGame = newGameId;

  BggRankingStore createStore() => BggRankingStore(
        fileService,
        BoardGamesSearchService(EnvironmentService(), FakeBggTokenService())
          ..pause = Duration.zero
          ..webClient = MockClient((request) async {
            if (isSlow && requests.length >= 4) {
              await Completer<void>().future;
            }
            return _answer(request);
          }),
        data.boardGamesStore,
      );

  late final hotViewModel =
      HotBoardGamesViewModel(data.boardGamesStore, _geekService, MockAnalyticsService());

  Response _answer(Request request) {
    final ids = request.url.queryParameters['id']!.split(',');
    requests.add(ids);
    if (isBroken) {
      return Response('', 401);
    }

    return Response('<items>${ids.map(_describe).join()}</items>', 200);
  }

  String _describe(String id) {
    final index = bggBestGameIds.indexOf(id);
    final rank = switch (id) {
      _ when id == idOfNewGame => '$_rankOfNewGame',
      newGameId || 'unranked' => 'Not Ranked',
      _ => '${index + (index + 1 < _rankOfNewGame ? 1 : 2)}',
    };
    final isCoop = index.isEven;
    return '''
<item type="boardgame" id="$id">
  <name type="primary" value="Game $id"/>
  <yearpublished value="${2000 + index % 26}"/>
  <minplayers value="${1 + index % 3}"/><maxplayers value="${4 + index % 3}"/>
  <minplaytime value="30"/><maxplaytime value="${60 + index % 4 * 30}"/>
  ${isCoop ? '<link type="boardgamemechanic" id="2023" value="Cooperative Game"/>' : ''}
  <statistics><ratings>
    <average value="${8.6 - index / 100}"/>
    <ranks><rank type="subtype" name="boardgame" value="$rank"/></ranks>
    <averageweight value="${1.5 + index % 3}"/>
  </ratings></statistics>
</item>''';
  }
}
