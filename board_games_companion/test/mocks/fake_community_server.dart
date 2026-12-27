import 'dart:convert';

import 'package:board_games_companion/models/community/community_models.dart';
import 'package:board_games_companion/services/community_client.dart';
import 'package:board_games_companion/stores/community_store.dart';
import 'package:http/http.dart';
import 'package:http/testing.dart';

import 'player_statistics_test_data.dart';
import 'temporary_file_service.dart';

/// Answers like the real server, with one community of three members and three tables.
class FakeCommunityServer {
  FakeCommunityServer({this.hasProfile = true}) {
    client = CommunityClient(fileService)..client = MockClient(_answer);
    store = CommunityStore(client, (PlayerStatisticsTestData()..ownAllGames()).boardGamesStore);
  }

  static const alexId = 'alex-id';
  static const blakeId = 'blake-id';
  static const caseyId = 'casey-id';
  static const communityId = 'community-id';

  final fileService = TemporaryFileService();
  final List<({String path, Json body, Map<String, String> headers})> requests = [];
  late final CommunityClient client;
  late final CommunityStore store;
  bool hasProfile;

  /// Overrides the answer of a path, for example to make it fail.
  final Map<String, Response> answers = {};

  /// Every function called so far, together with its parameters.
  Json? parametersOf(String function) {
    for (final request in requests.reversed) {
      if (request.path == '/rest/v1/rpc/$function') {
        return request.body;
      }
    }
    return null;
  }

  static Json session({int expiresIn = 3600, String token = 'token'}) => {
        'access_token': token,
        'refresh_token': 'refresh-$token',
        'expires_in': expiresIn,
        'user': {'id': alexId},
      };

  Future<Response> _answer(Request request) async {
    final body = request.body.isEmpty ? <String, dynamic>{} : jsonDecode(request.body) as Json;
    requests.add((path: request.url.path, body: body, headers: request.headers));
    final answer = answers[request.url.path];
    if (answer != null) {
      return answer;
    }

    final Object? json = switch (request.url.pathSegments.last) {
      'signup' || 'token' => session(),
      'profiles' => [
          if (hasProfile) {'id': alexId, 'username': 'alex'},
        ],
      'friendships' => [
          _friendship(blakeId, 'blake', isAccepted: true),
          _friendship(caseyId, 'casey', isAccepted: false),
        ],
      'community_members' => request.url.queryParameters['select']!.contains('shares_games')
          ? [
              {
                'shares_games': true,
                'community': {'id': communityId, 'name': 'TNDice', 'owner_id': alexId},
              },
            ]
          : [
              _user(alexId, 'alex'),
              _user(blakeId, 'blake'),
              _user(caseyId, 'casey'),
            ],
      'community_invites' => request.url.queryParameters.containsKey('user_id')
          ? [
              {
                'community': {'id': 'other', 'name': 'Sunday Players'},
                'inviter': {'username': 'blake'},
              },
            ]
          : <Json>[],
      'community_codes' => [
          {'code': 'A1B2C3D4E5'},
        ],
      'game_tables' => _tables,
      'community_games' => [
          _game(alexId, '1', 'Brass', minutes: 120),
          _game(blakeId, '1', 'Brass', minutes: 120),
          _game(blakeId, '2', 'Azul', minutes: 45, imageUrl: 'assets/icons/eagle.png'),
          _game(caseyId, '3', 'Duel', minutes: 30, maxPlayers: 2),
          _game(caseyId, '4', 'Brass: More', isExpansion: true),
        ],
      'save_table' => 'new-table',
      _ => null,
    };
    return Response(
      jsonEncode(json),
      200,
      headers: {'content-type': 'application/json; charset=utf-8'},
    );
  }

  Json _friendship(String id, String username, {required bool isAccepted}) => {
        'requester_id': id,
        'is_accepted': isAccepted,
        'requester': {'id': id, 'username': username},
        'addressee': {'id': alexId, 'username': 'alex'},
      };

  Json _user(String id, String username) => {
        'user': {'id': id, 'username': username},
      };

  Json _game(
    String userId,
    String id,
    String name, {
    int? minutes,
    int maxPlayers = 4,
    bool isExpansion = false,
    String? imageUrl,
  }) =>
      {
        'user_id': userId,
        'game_id': id,
        'name': name,
        'min_players': 2,
        'max_players': maxPlayers,
        'minutes': minutes,
        'is_expansion': isExpansion,
        'image_url': imageUrl,
      };

  List<Json> get _tables => [
        _table('mine', alexId, 'Brass', 'closed', 4, {alexId: 'joined', blakeId: 'invited'}),
        _table('invited', blakeId, 'Azul', 'hidden', 3, {blakeId: 'joined', alexId: 'invited'}),
        _table('open', caseyId, 'Duel', 'open', 2, {caseyId: 'joined'}),
      ];

  Json _table(
    String id,
    String hostId,
    String gameName,
    String visibility,
    int seats,
    Map<String, String> players,
  ) =>
      {
        'id': id,
        'community_id': communityId,
        'community': {'name': 'TNDice'},
        'host_id': hostId,
        'game_id': null,
        'game_name': gameName,
        'starts_at': DateTime.now().toUtc().add(const Duration(days: 3)).toIso8601String(),
        'location': 'Chez Blake',
        'notes': '',
        'seats': seats,
        'visibility': visibility,
        'is_cancelled': false,
        'players': [
          for (final player in players.entries)
            {
              'user_id': player.key,
              'status': player.value,
              'profile': {'username': player.key.split('-').first},
            },
        ],
      };
}
