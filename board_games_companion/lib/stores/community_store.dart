import 'dart:convert';

import 'package:collection/collection.dart';
import 'package:injectable/injectable.dart';
import 'package:mobx/mobx.dart';

import '../common/app_text.dart';
import '../extensions/string_extensions.dart';
import '../models/community/community_models.dart';
import '../models/hive/board_game_details.dart';
import '../services/community_client.dart';
import '../services/community_tables.dart';
import 'board_games_store.dart';
import 'player_extras_store.dart';

/// The account, friends, communities and planned tables of the user, as last seen on the server.
///
/// Every method that talks to the server throws a [CommunityException] when it fails.
@singleton
class CommunityStore {
  CommunityStore(this._client, this._boardGamesStore, this._extrasStore);

  static const Duration _pastTables = Duration(days: 60);

  final CommunityClient _client;
  final BoardGamesStore _boardGamesStore;
  final PlayerExtrasStore _extrasStore;

  /// For whoever keeps something that belongs to the account.
  final List<void Function()> onSignedOut = [];

  /// For whoever loads something else that comes with the communities.
  final List<Future<void> Function()> onRefreshed = [];

  /// For whoever needs the members of a community that was just loaded.
  final List<Future<void> Function()> onCommunityLoaded = [];

  final Observable<bool> _isSignedIn = Observable(false);
  final Observable<bool> _isLoaded = Observable(false);
  final Observable<CommunityUser?> _me = Observable(null);
  final ObservableList<Friendship> friendships = ObservableList();
  final ObservableList<Community> communities = ObservableList();
  final ObservableList<CommunityInvite> invites = ObservableList();
  final ObservableList<GameTable> tables = ObservableList();
  final ObservableMap<String, CommunityDetails> _details = ObservableMap();

  String? _lastSharedGames;

  bool get isSignedIn => _isSignedIn.value;
  bool get isLoaded => _isLoaded.value;

  /// Null until the user picks a username.
  CommunityUser? get me => _me.value;

  List<CommunityUser> get friends => friendships
      .where((friendship) => friendship.isAccepted)
      .map((friendship) => friendship.user)
      .toList();

  final Observable<bool> _hasPictures = Observable(true);

  /// False when the database has no place for photos and logos yet.
  bool get hasPictures => _hasPictures.value;

  /// Somebody that the user has seen before, with their photo.
  CommunityUser? user(String id) => [
        if (me != null) me!,
        ...friendships.map((friendship) => friendship.user),
        for (final community in communities) ...community.members,
        for (final details in _details.values) ...details.members,
      ].firstWhereOrNull((user) => user.id == id);

  /// Everybody and everything that may have a picture.
  Set<String> get pictureIds => {
        me?.pictureId,
        for (final friendship in friendships) friendship.user.pictureId,
        for (final invite in invites) invite.pictureId,
        for (final community in communities) ...[
          community.pictureId,
          for (final member in community.members) member.pictureId,
        ],
        for (final details in _details.values)
          for (final user in [...details.members, ...details.invited]) user.pictureId,
      }.nonNulls.toSet();

  Community? community(String id) => communities.firstWhereOrNull((c) => c.id == id);
  CommunityDetails? details(String communityId) => _details[communityId];

  /// The photo of the game on the table, from the community or from this phone.
  String? imageUrlOf(GameTable table) => photoOf(table.gameName, gameId: table.gameId);

  /// The photo of a game, the same one as in the collections of the user.
  ///
  /// Different games may have the same name, and this phone also knows games that nobody here has,
  /// so those come last. [playPhoto] is the one that came with the plays.
  String? photoOf(String gameName, {String? gameId, String? playPhoto}) {
    final name = normalizeName(gameName);
    bool hasPhoto(String? url) => url != null && url.isNotEmpty;
    final knownGames = _boardGamesStore.allBoardGames
        .where((game) =>
            hasPhoto(game.thumbnailUrl) &&
            (game.id == gameId || normalizeName(game.name) == name))
        // The exact game first
        .sortedBy<num>((game) => game.id == gameId ? 0 : 1);
    String? photoWhere(bool Function(BoardGameDetails game) test) =>
        knownGames.firstWhereOrNull(test)?.thumbnailUrl;

    return photoWhere((game) => game.isOwned ?? false) ??
        photoWhere((game) => game.isInAnyCollection) ??
        communities
            .expand((community) => details(community.id)?.games ?? const <CommunityGame>[])
            .where((game) =>
                hasPhoto(game.imageUrl) &&
                (game.ids.contains(gameId) || normalizeName(game.name) == name))
            .firstOrNull
            ?.imageUrl ??
        photoWhere((game) => game.id == gameId) ??
        (hasPhoto(playPhoto) ? playPhoto : null) ??
        knownGames.firstOrNull?.thumbnailUrl;
  }

  /// Whether the user owns the game, shared or not.
  bool isMyGame(String name, {String? gameId}) {
    final searchedName = normalizeName(name);
    return _boardGamesStore.allBoardGames.any((game) =>
        (game.isOwned ?? false) &&
        (game.id == gameId || normalizeName(game.name) == searchedName));
  }

  GameTable? table(String id) =>
      tables.firstWhereOrNull((table) => table.id == id) ??
      _details.values
          .expand((details) => details.tables)
          .firstWhereOrNull((table) => table.id == id);

  Future<void> load() async {
    await _client.load();
    runInAction(() => _isSignedIn.value = _client.isSignedIn);
  }

  Future<void> signUp(String email, String password) async {
    await _client.signUp(email, password);
    await _signedIn();
  }

  Future<void> signIn(String email, String password) async {
    await _client.signIn(email, password);
    await _signedIn();
  }

  Future<void> requestPasswordCode(String email) => _client.requestPasswordCode(email);

  /// The code signs the user in, after which any password can be set.
  Future<void> resetPassword(String email, String code, String password) async {
    await _client.signInWithCode(email, code);
    try {
      await _client.changePassword(password);
    } finally {
      await _signedIn();
    }
  }

  Future<void> signOut() async {
    await _client.signOut();
    _clear();
  }

  Future<void> deleteAccount() async {
    await _client.call('delete_account');
    await _client.forget();
    _clear();
  }

  /// Throws when the user still runs a community with other members.
  ///
  /// Has to be known before their photos are deleted.
  Future<void> checkCanDeleteAccount() async {
    await refresh();
    final myId = me?.id;
    final ownIds = [
      for (final community in communities)
        if (community.ownerId == myId) community.id,
    ];
    if (ownIds.isEmpty) {
      return;
    }

    final otherMembers = await _client.select('community_members', {
      'community_id': 'in.(${ownIds.join(',')})',
      'user_id': 'neq.$myId',
      'select': 'user_id',
      'limit': '1',
    });
    if (otherMembers.isNotEmpty) {
      throw CommunityException(AppText.communityErrors['still_owner']!, code: 'still_owner');
    }
  }

  Future<void> changePassword(String password) => _client.changePassword(password);

  Future<void> createProfile(String username) =>
      _change('create_profile', {'p_username': username});

  /// The username stays, so that friends can still find the user.
  Future<void> setDisplayName(String name) => _change('set_display_name', {'p_name': name});

  int _compareNames(CommunityUser user, CommunityUser otherUser) =>
      user.name.toLowerCase().compareTo(otherUser.name.toLowerCase());

  /// Loads everything but the details of the communities.
  Future<void> refresh() async {
    try {
      await _refresh();
    } finally {
      // The session might have expired for good
      if (!_client.isSignedIn && isSignedIn) {
        _clear();
      }
    }
  }

  Future<void> _refresh() async {
    final userId = _client.userId;
    if (userId == null) {
      return;
    }

    final profiles = await _client.select('profiles', {'id': 'eq.$userId', 'select': '*'});
    if (profiles.isEmpty) {
      runInAction(() {
        _me.value = null;
        _isLoaded.value = true;
      });
      return;
    }

    final [friendshipRows, memberRows, everyMemberRows, inviteRows, tableRows] = await Future.wait([
      _client.select('friendships', {
        'select': 'requester_id,is_accepted,'
            'requester:profiles!friendships_requester_id_fkey(*),'
            'addressee:profiles!friendships_addressee_id_fkey(*)',
      }),
      _client.select('community_members', {
        'user_id': 'eq.$userId',
        // Older servers don't know all of the columns
        'select': '*,community:communities(*)',
      }),
      _client.select('community_members', {'select': 'community_id,user:profiles(*)'}),
      _client.select('community_invites', {
        'user_id': 'eq.$userId',
        'select': 'community:communities(*),'
            'inviter:profiles!community_invites_invited_by_fkey(*)',
      }),
      _client.selectTables({
        'starts_at': 'gte.${_sinceYesterday()}',
        'is_cancelled': 'is.false',
      }),
    ]);

    runInAction(() {
      // Users are equal by their id, so a new name alone wouldn't be noticed
      _me.value = null;
      _me.value = CommunityUser.fromJson(profiles.single);
      _hasPictures.value = profiles.single.containsKey('picture_id');
      _replace(friendships, [
        for (final row in friendshipRows)
          Friendship(
            user: CommunityUser.fromJson(
              row[row['requester_id'] == userId ? 'addressee' : 'requester'] as Json,
            ),
            isAccepted: row['is_accepted'] as bool,
            isSentByMe: row['requester_id'] == userId,
          ),
      ]..sort((friendship, other) => _compareNames(friendship.user, other.user)));
      _replace(communities, [
        for (final row in memberRows)
          Community(
            id: (row['community'] as Json)['id'] as String,
            name: (row['community'] as Json)['name'] as String,
            ownerId: (row['community'] as Json)['owner_id'] as String,
            sharesGames: row['shares_games'] as bool,
            canShareAllPlays: row.containsKey('shares_all_plays'),
            sharesAllPlays: row['shares_all_plays'] as bool?,
            pictureId: (row['community'] as Json)['picture_id'] as String?,
            members: [
              for (final memberRow in everyMemberRows)
                if (memberRow['community_id'] == (row['community'] as Json)['id'])
                  CommunityUser.fromJson(memberRow['user'] as Json),
            ]..sort((user, otherUser) => _compareNames(user, otherUser)),
          ),
      ]..sort((community, other) =>
          community.name.toLowerCase().compareTo(other.name.toLowerCase())));
      _replace(invites, [
        for (final row in inviteRows)
          CommunityInvite(
            communityId: (row['community'] as Json)['id'] as String,
            communityName: (row['community'] as Json)['name'] as String,
            invitedBy: CommunityUser.fromJson(row['inviter'] as Json?, id: '').name,
            pictureId: (row['community'] as Json)['picture_id'] as String?,
          ),
      ]);
      _replace(tables, tableRows.map((row) => GameTable.fromJson(row)).toList());
      _isLoaded.value = true;
    });

    for (final load in onRefreshed) {
      await load();
    }
    await _shareGames();
  }

  Future<void> loadCommunity(String communityId) async {
    await refresh();
    if (community(communityId) == null) {
      runInAction(() => _details.remove(communityId));
      return;
    }

    final inCommunity = {'community_id': 'eq.$communityId'};
    final [memberRows, inviteRows, tableRows, codeRows] = await Future.wait([
      _client.select('community_members', {
        ...inCommunity,
        'select': 'user:profiles(*)',
      }),
      _client.select('community_invites', {
        ...inCommunity,
        'select': 'user:profiles!community_invites_user_id_fkey(*)',
      }),
      _client.selectTables({
        ...inCommunity,
        'starts_at': 'gte.${_toServer(DateTime.now().subtract(_pastTables))}',
      }),
      _client.select('community_codes', {...inCommunity, 'select': 'code'}),
    ]);
    final gameRows = await _client.call('community_games', {'p_community': communityId});

    List<CommunityUser> usersOf(List<Json> rows) =>
        rows.map((row) => CommunityUser.fromJson(row['user'] as Json)).toList()
          ..sort((user, otherUser) => _compareNames(user, otherUser));
    final members = usersOf(memberRows);
    runInAction(() => _details[communityId] = CommunityDetails(
          members: members,
          invited: usersOf(inviteRows),
          games: groupCommunityGames(
            (gameRows as List<dynamic>).cast<Json>(),
            members,
            ownImages: {
              for (final game in _boardGamesStore.allBoardGames) game.id: game.thumbnailUrl ?? '',
            },
          ),
          tables: tableRows.map((row) => GameTable.fromJson(row)).toList(),
          code: codeRows.firstOrNull?['code'] as String?,
        ));
    for (final load in onCommunityLoaded) {
      await load();
    }
  }

  Future<void> sendFriendRequest(String username) =>
      _change('send_friend_request', {'p_username': username});
  Future<void> acceptFriend(String userId) => _change('accept_friend', {'p_user': userId});
  Future<void> removeFriend(String userId) => _change('remove_friend', {'p_user': userId});

  /// The [logo] is a small JPEG in base64.
  Future<void> createCommunity(String name, {String? logo}) async {
    final id = await _client.call('create_community', {'p_name': name}) as String?;
    try {
      if (logo != null) {
        await setPicture(logo, communityId: id);
      }
    } finally {
      // The community exists either way
      await refresh();
    }
  }

  /// Changes the logo of a community, or without a [communityId] the photo of the user.
  /// Null takes the picture away.
  Future<void> setPicture(String? picture, {String? communityId}) =>
      _change('set_picture', {'p_community': communityId, 'p_image': picture});

  Future<void> setSharesAllPlays(String communityId, {required bool isShared}) =>
      _change('set_shares_all_plays', {'p_community': communityId, 'p_shares': isShared});

  Future<void> joinWithCode(String code) => _change('join_with_code', {'p_code': code});
  Future<void> answerInvite(String communityId, {required bool isAccepted}) =>
      _change('answer_invite', {'p_community': communityId, 'p_accept': isAccepted});

  Future<void> renameCommunity(String communityId, String name) =>
      _changeCommunity(communityId, 'rename_community', {'p_name': name});
  Future<void> renewCode(String communityId) => _changeCommunity(communityId, 'renew_code');
  Future<void> deleteCommunity(String communityId) =>
      _changeCommunity(communityId, 'delete_community');
  Future<void> giveCommunity(String communityId, String userId) =>
      _changeCommunity(communityId, 'give_community', {'p_user': userId});
  Future<void> inviteToCommunity(String communityId, String username) =>
      _changeCommunity(communityId, 'invite_to_community', {'p_username': username});

  /// Removing oneself means leaving.
  Future<void> removeMember(String communityId, String userId) =>
      _changeCommunity(communityId, 'remove_member', {'p_user': userId});
  Future<void> setSharesGames(String communityId, {required bool sharesGames}) =>
      _changeCommunity(communityId, 'set_shares_games', {'p_shares': sharesGames});

  /// Creates a table, or changes the one with [tableId]. The [invitedIds] get invited to it.
  Future<void> saveTable({
    required String? tableId,
    required String communityId,
    required String? gameId,
    required String gameName,
    required DateTime startsAt,
    required String location,
    required String notes,
    required int seats,
    required TableVisibility visibility,
    Set<String> invitedIds = const {},
  }) async {
    final id = await _client.call('save_table', {
      'p_table': tableId,
      'p_community': communityId,
      'p_game_id': gameId,
      'p_game_name': gameName,
      'p_starts_at': _toServer(startsAt),
      'p_location': location,
      'p_notes': notes,
      'p_seats': seats,
      'p_visibility': visibility.name,
    });
    if (invitedIds.isNotEmpty) {
      await _client.call('invite_to_table', {'p_table': id, 'p_users': invitedIds.toList()});
    }
    await loadCommunity(communityId);
  }

  /// Completes a game of the user that has no number of players, so that it's asked only once.
  Future<void> setMaxPlayers(CommunityGame communityGame, int maxPlayers) async {
    final game = _boardGamesStore.allBoardGames.firstWhereOrNull(
      (game) => (game.isOwned ?? false) && communityGame.ids.contains(game.id),
    );
    if (game != null && (game.maxPlayers ?? 0) <= 1) {
      await _boardGamesStore.addOrUpdateBoardGame(game.copyWith(maxPlayers: maxPlayers));
    }
  }

  Future<void> cancelTable(GameTable table) => _changeTable(table, 'cancel_table');
  Future<void> joinTable(GameTable table) => _changeTable(table, 'join_table');
  Future<void> leaveTable(GameTable table) => _changeTable(table, 'leave_table');
  Future<void> inviteToTable(GameTable table, Set<String> userIds) =>
      _changeTable(table, 'invite_to_table', {'p_users': userIds.toList()});
  Future<void> removeFromTable(GameTable table, String userId) =>
      _changeTable(table, 'remove_from_table', {'p_user': userId});

  /// Starts a vote or changes it. Without options there is no vote anymore.
  Future<void> setTableOptions(
    GameTable table,
    TableVoteKind kind,
    List<TableOption> options,
  ) =>
      _changeTable(table, 'set_table_options', {
        'p_kind': kind.name,
        'p_options': [
          for (final option in options)
            {
              if (option.startsAt != null) 'starts_at': _toServer(option.startsAt!),
              if (option.gameName != null) ...{
                'game_id': option.gameId,
                'game_name': option.gameName,
              },
            },
        ],
      });

  Future<void> vote(GameTable table, TableOption option, {required bool isFor}) async {
    await _client.call('vote_for', {'p_option': option.id, 'p_is_for': isFor});
    await loadCommunity(table.communityId);
  }

  /// Adds something to a vote that the host has started, and votes for it.
  Future<void> proposeOption(GameTable table, TableOption option) =>
      _changeTable(table, 'propose_option', {
        'p_kind': option.kind.name,
        'p_starts_at': option.startsAt == null ? null : _toServer(option.startsAt!),
        'p_game_id': option.gameId,
        'p_game_name': option.gameName,
      });

  Future<void> withdrawOption(GameTable table, TableOption option) async {
    await _client.call('withdraw_option', {'p_option': option.id});
    await loadCommunity(table.communityId);
  }

  /// Ends the vote. The table gets no more seats than [maxSeats].
  Future<void> chooseOption(GameTable table, TableOption option, {int? maxSeats}) async {
    await _client.call('choose_option', {'p_option': option.id, 'p_max_seats': maxSeats});
    await loadCommunity(table.communityId);
  }

  Future<void> _change(String function, Json parameters) async {
    await _client.call(function, parameters);
    await refresh();
  }

  Future<void> _changeCommunity(
    String communityId,
    String function, [
    Json parameters = const {},
  ]) async {
    await _client.call(function, {'p_community': communityId, ...parameters});
    await loadCommunity(communityId);
  }

  Future<void> _changeTable(
    GameTable table,
    String function, [
    Json parameters = const {},
  ]) async {
    await _client.call(function, {'p_table': table.id, ...parameters});
    await loadCommunity(table.communityId);
  }

  /// Sends the owned games, but only when something has changed.
  Future<void> _shareGames() async {
    if (!communities.any((community) => community.sharesGames) ||
        // A notification opens this page before the games are there
        _boardGamesStore.allBoardGames.isEmpty) {
      return;
    }

    final games = [
      for (final game in _boardGamesStore.allBoardGames)
        if (game.isOwned ?? false) _toSharedGame(game),
    ];
    final sharedGames = jsonEncode(games);
    if (sharedGames != _lastSharedGames) {
      await _client.call('share_games', {'p_games': games});
      _lastSharedGames = sharedGames;
    }
  }

  /// Only what is needed to plan a game: no ratings, prices or plays.
  Json _toSharedGame(BoardGameDetails game) => {
        'game_id': game.id,
        'name': game.name,
        'min_players': _known(game.minPlayers),
        'max_players': _known(game.maxPlayers),
        'minutes': _known(game.maxPlaytime ?? game.minPlaytime),
        'is_expansion': game.isExpansion ?? false,
        'image_url': bggPhotoOrNull(game.thumbnailUrl),
        'base_game_id': _extrasStore.baseGameIds[game.id],
      };

  /// Zero means unknown on BGG.
  int? _known(int? value) => (value ?? 0) > 0 ? value : null;

  Future<void> _signedIn() async {
    runInAction(() => _isSignedIn.value = true);
    await refresh();
  }

  void _clear() {
    _lastSharedGames = null;
    for (final forget in onSignedOut) {
      forget();
    }
    runInAction(() {
      _isSignedIn.value = false;
      _isLoaded.value = false;
      _me.value = null;
      friendships.clear();
      communities.clear();
      invites.clear();
      tables.clear();
      _details.clear();
    });
  }

  void _replace<T>(ObservableList<T> list, List<T> items) => list
    ..clear()
    ..addAll(items);

  String _sinceYesterday() => _toServer(DateTime.now().subtract(const Duration(hours: 12)));

  String _toServer(DateTime date) => date.toUtc().toIso8601String();
}

/// Photos taken with the phone stay on the phone.
String? bggPhotoOrNull(String? url) =>
    (url?.startsWith('https://cf.geekdo-images.com/') ?? false) ? url : null;

/// One entry per game, with all its owners.
///
/// Games created by hand have a different id on every phone, so the name counts as well.
List<CommunityGame> groupCommunityGames(
  List<Json> rows,
  List<CommunityUser> members, {
  Map<String, String> ownImages = const {},
}) {
  final membersById = {for (final member in members) member.id: member};
  final games = groupBy(rows, (Json row) => (row['name'] as String).trim().toLowerCase());
  return [
    for (final sameGames in games.values)
      CommunityGame(
        id: sameGames.first['game_id'] as String,
        name: sameGames.first['name'] as String,
        owners: {
          for (final row in sameGames)
            if (membersById.containsKey(row['user_id'])) membersById[row['user_id']]!,
        }.toList(),
        minPlayers: _firstKnown(sameGames, 'min_players'),
        maxPlayers: sameGames.map((row) => row['max_players'] as int?).nonNulls.maxOrNull,
        minutes: _firstKnown(sameGames, 'minutes'),
        isExpansion: sameGames.any((row) => row['is_expansion'] as bool),
        imageUrl: sameGames
            .expand((row) => [row['image_url'] as String?, ownImages[row['game_id']]])
            .firstWhereOrNull((url) => url?.isNotEmpty ?? false),
        ids: sameGames.map((row) => row['game_id'] as String).toSet(),
        baseGameIds: sameGames
            .map((row) => row['base_game_id'] as String?)
            .nonNulls
            .where((id) => id != PlayerExtrasStore.noBaseGameId)
            .toSet(),
      ),
  ]..sort((game, otherGame) => game.name.toLowerCase().compareTo(otherGame.name.toLowerCase()));
}

int? _firstKnown(List<Json> rows, String column) =>
    rows.map((row) => row[column] as int?).nonNulls.firstOrNull;
