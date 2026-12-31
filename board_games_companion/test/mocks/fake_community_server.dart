import 'dart:convert';
import 'dart:io';

import 'package:board_games_companion/models/community/community_models.dart';
import 'package:board_games_companion/services/bgg_token_service.dart';
import 'package:board_games_companion/services/community_client.dart';
import 'package:board_games_companion/stores/community_media_store.dart';
import 'package:board_games_companion/stores/community_pictures_store.dart';
import 'package:board_games_companion/stores/community_plays_store.dart';
import 'package:board_games_companion/stores/community_store.dart';
import 'package:board_games_companion/stores/community_token_store.dart';
import 'package:board_games_companion/stores/game_owners_store.dart';
import 'package:http/http.dart';
import 'package:http/testing.dart';

import 'player_statistics_test_data.dart';
import 'temporary_file_service.dart';

/// Answers like the real server, with one community of three members and three tables.
class FakeCommunityServer {
  FakeCommunityServer({this.hasProfile = true}) {
    client = CommunityClient(fileService)..client = MockClient(_answer);
    data = PlayerStatisticsTestData()..ownAllGames();
    store = CommunityStore(client, data.boardGamesStore, data.extrasStore);
    tokenService = BggTokenService(fileService);
    tokenStore = CommunityTokenStore(client, store, tokenService);
    playsStore = CommunityPlaysStore(
      client,
      store,
      data.playersStore,
      data.playthroughsStore,
      data.scoresStore,
      data.boardGamesStore,
      data.extrasStore,
      fileService,
    );
    picturesStore = CommunityPicturesStore(
      client,
      store,
      data.playersStore,
      data.extrasStore,
      fileService,
    )..shrink = (_) async => 'small picture';
    mediaStore = CommunityMediaStore(client, store, data.extrasStore, fileService)
      ..webClient = MockClient((_) async => Response(jsonEncode({'title': 'How to play'}), 200));
  }

  /// Knows whose the games are.
  late final ownersStore = GameOwnersStore(data.extrasStore, data.playersStore, store);

  static const alexId = 'alex-id';
  static const blakeId = 'blake-id';
  static const caseyId = 'casey-id';
  static const communityId = 'community-id';

  /// What Blake wants to be called.
  String? blakeName;

  final fileService = TemporaryFileService();
  final List<({String path, Json body, Map<String, String> headers})> requests = [];
  late final CommunityClient client;
  late final CommunityStore store;
  late final PlayerStatisticsTestData data;
  late final CommunityPlaysStore playsStore;
  late final CommunityMediaStore mediaStore;
  late final CommunityPicturesStore picturesStore;
  late final BggTokenService tokenService;
  late final CommunityTokenStore tokenStore;

  /// What the community shares, null for nothing.
  String? sharedToken;
  bool hasProfile;

  /// Whether the database already has a place for photos.
  bool knowsPictures = true;

  /// Whether the database already knows about sharing all plays.
  bool asksAboutPlays = false;

  /// Every play is another game, and Alex scores less than Blake at the first one.
  bool hasManyGames = false;

  /// Three plays of the year before, that Blake has won.
  bool hasLastYear = false;

  /// The table of alex has just started, with everybody.
  bool isTableNow = false;

  /// What the recorder has noted with the first play, null for a server that is out of date.
  String? note;

  /// Points of Alex in the first play.
  int points = 40;

  /// Whether the players of the table of Blake have proposed games.
  bool hasProposal = false;

  /// Whether Blake has a photo of Karim, who has no account, and of Casey.
  bool hasPlayerPhotos = false;

  /// Whose phone the plays come from.
  String recorderId = alexId;

  /// The logo of the community and the photo of Blake.
  String? pictureId;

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
    final isFile = request.url.path.startsWith('/storage/');
    final body = isFile || request.body.isEmpty
        ? <String, dynamic>{}
        : jsonDecode(request.body) as Json;
    requests.add((path: request.url.path, body: body, headers: request.headers));
    final answer = answers[request.url.path];
    if (answer != null) {
      return answer;
    }

    if (isFile && request.method == 'GET') {
      return Response.bytes(File('assets/icons/eagle.png').readAsBytesSync(), 200);
    }

    final Object? json = switch (request.url.pathSegments.last) {
      'signup' || 'token' || 'verify' => session(),
      'recover' => <String, dynamic>{},
      'pictures' => [
          {
            'id': pictureId,
            'image': base64Encode(File('assets/icons/eagle.png').readAsBytesSync()),
          },
        ],
      'player_photos' => [
          if (hasPlayerPhotos) ...[
            {'id': 'karim', 'name': 'Karim', 'user_id': null, 'image': _eagle},
            {'id': 'casey', 'name': 'Cas', 'user_id': caseyId, 'image': _eagle},
          ],
        ],
      'profiles' => [
          if (hasProfile)
            {
              'id': alexId,
              'username': 'alex',
              'display_name': parametersOf('set_display_name')?['p_name'],
              if (knowsPictures) 'picture_id': null,
            },
        ],
      'friendships' => [
          _friendship(blakeId, 'blake', isAccepted: true),
          _friendship(caseyId, 'casey', isAccepted: false),
        ],
      'community_members' => request.url.queryParameters['select']!.contains('community:')
          ? [
              {
                'shares_games': true,
                if (asksAboutPlays)
                  'shares_all_plays': parametersOf('set_shares_all_plays')?['p_shares'],
                'community': {
                  'id': communityId,
                  'name': 'TNDice',
                  'owner_id': alexId,
                  'picture_id': pictureId,
                },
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
      'table_options' => [
          _option('d1', 'open', date: DateTime.now().add(const Duration(days: 3)), voters: ['blake']),
          _option('d2', 'open', date: DateTime.now().add(const Duration(days: 8)), voters: []),
          _option('g1', 'mine', gameName: 'Brass', voters: ['blake']),
          _option('g2', 'mine', gameName: 'Duel', voters: ['blake', 'casey']),
          if (hasProposal) ...[
            {
              ..._option('p1', 'invited', gameName: 'Root', voters: ['casey']),
              'proposed_by': caseyId,
            },
            {
              ..._option('p2', 'invited', gameName: 'Inis', voters: ['alex']),
              'proposed_by': alexId,
            },
          ],
        ],
      'community_games' => [
          _game(alexId, '1', 'Brass', minutes: 120),
          _game(blakeId, '1', 'Brass', minutes: 120),
          _game(blakeId, '2', 'Azul', minutes: 45, imageUrl: 'assets/icons/eagle.png'),
          _game(caseyId, '3', 'Duel', minutes: 30, maxPlayers: 2),
          _game(caseyId, '4', 'Brass: More', isExpansion: true, maxPlayers: 6),
        ],
      'share_token' => () {
          sharedToken = body['p_token'] as String?;
          return null;
        }(),
      'community_tokens' => [
          if (sharedToken != null) {'community_id': communityId, 'token': sharedToken},
        ],
      'save_table' => 'new-table',
      'community_plays' => {
          'is_shared': true,
          if (note != null) 'has_details': true,
          'plays': [
            for (var i = 0; i < 8; i++) _play(i),
            if (hasLastYear)
              for (var i = 0; i < 6; i++) _oldPlay(i),
          ],
        },
      'photos_size' => 123456789,
      'add_photo' => 'new-photo',
      'photos' => [
          for (var i = 0; i < 5; i++)
            {
              'id': 'photo$i',
              'community_id': communityId,
              'user_id': i.isEven ? alexId : blakeId,
              'user': {'username': i.isEven ? 'alex' : 'blake'},
              'game_id': '$i',
              'game_name': i < 3 ? 'Brass' : 'Azul',
              'caption': 'Evening $i',
              'taken_at': DateTime.utc(2026, 12, 20 - i, 20).toIso8601String(),
              'player_ids': [alexId, if (i.isOdd) caseyId],
            },
        ],
      'guides' => [
          _guide('g1', alexId, 'Brass', 'Brass in 10 minutes', 'fr', 'https://youtube.com/playlist?list=x'),
          _guide('g2', blakeId, 'Azul', 'Azul explained', 'en', 'https://example.com/azul'),
        ],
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
        'requester': {
          'id': id,
          'username': username,
          if (username == 'blake') ...{'display_name': blakeName, 'picture_id': pictureId},
        },
        'addressee': {'id': alexId, 'username': 'alex'},
      };

  Json _oldPlay(int index) => {
        ..._play(0),
        'play_id': 'old$index',
        'game_id': index.isEven ? '1' : '9',
        'game_name': index.isEven ? 'Brass' : 'Root',
        'played_at': DateTime(DateTime.now().year - 1, 6, index + 1).toUtc().toIso8601String(),
      };

  static final String _eagle = base64Encode(File('assets/icons/eagle.png').readAsBytesSync());
  final DateTime _startedAt = DateTime.now();

  /// In the current year, also in January.
  DateTime _dayOf(int index) {
    final now = _startedAt;
    final day = now.subtract(Duration(days: 20 * index + 1));
    final earliest = DateTime(now.year, 1, 1, 0, 8 - index);
    return day.isBefore(earliest) ? earliest : day;
  }

  Json _play(int index) => {
        'recorder_id': recorderId,
        'play_id': 'play$index',
        'game_id': hasManyGames ? 'many$index' : (index.isEven ? '1' : '2'),
        'game_name': hasManyGames
            ? const ['Zoo', 'Éclair', 'Farm', 'azul', 'Mars', 'Duel', 'Catan', 'Brass'][index]
            : (index.isEven ? 'Brass' : 'Azul'),
        'image_url': null,
        'is_coop': false,
        'is_lowest': false,
        'played_at': _dayOf(index).toUtc().toIso8601String(),
        'seconds': 5400,
        'players': [
          {'user_id': alexId, 'username': 'alex', 'points': index > 1 ? 50 : (index == 0 ? points : 40)},
          {'user_id': blakeId, 'username': 'blake', 'points': 42, 'first': true},
          {'points': 12, if (note != null) 'name': 'Karim'},
        ],
        if (note != null) ...{
          'notes': [
            if (index == 0)
              {'id': 'note', 'text': note, 'at': DateTime.utc(2026, 12, 20).toIso8601String()},
          ],
          'expansions': [
            if (index == 0) {'id': 'more', 'text': 'Brass: More'},
          ],
        },
      };

  Json _guide(
    String id,
    String userId,
    String gameName,
    String title,
    String language,
    String url,
  ) =>
      {
        'id': id,
        'community_id': communityId,
        'user_id': userId,
        'user': {'username': userId.split('-').first},
        'game_id': null,
        'game_name': gameName,
        'url': url,
        'title': title,
        'language': language,
        'created_at': DateTime.utc(2026, 12, 1).toIso8601String(),
      };

  Json _user(String id, String username) => {
        'community_id': communityId,
        'user': {
          'id': id,
          'username': username,
          if (username == 'blake') ...{'display_name': blakeName, 'picture_id': pictureId},
        },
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
        _table('mine', alexId, 'Brass', 'closed', 4, {
          alexId: 'joined',
          blakeId: isTableNow ? 'joined' : 'invited',
          if (isTableNow) caseyId: 'joined',
        }),
        _table('invited', blakeId, 'Azul', 'hidden', 3, {blakeId: 'joined', alexId: 'invited'}),
        _table('open', caseyId, 'Duel', 'open', 2, {caseyId: 'joined'}),
      ];

  Json _option(
    String id,
    String tableId, {
    required List<String> voters,
    DateTime? date,
    String? gameName,
  }) =>
      {
        'id': id,
        'table_id': tableId,
        'kind': date == null ? 'game' : 'date',
        'starts_at': date?.toUtc().toIso8601String(),
        'game_id': null,
        'game_name': gameName,
        'votes': [
          for (final voter in voters)
            {
              'user_id': '$voter-id',
              'profile': {'username': voter},
            },
        ],
      };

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
        'starts_at': DateTime.now()
            .toUtc()
            .add(isTableNow ? const Duration(minutes: -20) : const Duration(days: 3))
            .toIso8601String(),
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
