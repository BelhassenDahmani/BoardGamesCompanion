import 'dart:convert';
import 'dart:io';

import 'package:collection/collection.dart';
import 'package:injectable/injectable.dart';
import 'package:fimber/fimber.dart';
import 'package:flutter/foundation.dart';
import 'package:mobx/mobx.dart';
import 'package:uuid/uuid.dart';

import '../common/app_text.dart';
import '../extensions/string_extensions.dart';
import '../models/community/community_models.dart';
import '../models/community/game_champion.dart';
import '../models/community/plays_sharing.dart';
import '../models/community/shared_play.dart';
import '../models/hive/board_game_details.dart';
import '../models/hive/player.dart';
import '../models/hive/playthrough.dart';
import '../models/player_score.dart';
import '../services/community_client.dart';
import '../services/file_service.dart';
import '../utilities/community_history_planner.dart';
import '../utilities/game_champions_calculator.dart';
import '../utilities/shared_plays_converter.dart';
import 'board_games_store.dart';
import 'community_store.dart';
import 'player_extras_store.dart';
import 'players_store.dart';
import 'playthroughs_store.dart';
import 'scores_store.dart';

/// Plays that the members of the communities have shared with each other.
///
/// The user tells which player of this phone is which member. From then on the plays with them
/// show up in the statistics of that member, on every phone.
@singleton
class CommunityPlaysStore {
  CommunityPlaysStore(
    this._client,
    this._communityStore,
    this._playersStore,
    this._playthroughsStore,
    this._scoresStore,
    this._boardGamesStore,
    this._extrasStore,
    this._fileService,
  ) {
    _communityStore.onSignedOut.add(() {
      _loadedAt.clear();
      runInAction(() => _playsByCommunityId.clear());
    });
  }

  // Text files are left out of the backups
  static const String _fileName = 'community_shared_plays.txt';

  @visibleForTesting
  static Duration maxAge = const Duration(seconds: 30);

  final CommunityClient _client;
  final CommunityStore _communityStore;
  final PlayersStore _playersStore;
  final PlaythroughsStore _playthroughsStore;
  final ScoresStore _scoresStore;
  final BoardGamesStore _boardGamesStore;
  final PlayerExtrasStore _extrasStore;
  final FileService _fileService;

  final ObservableMap<String, CommunityPlays> _playsByCommunityId = ObservableMap();
  final Map<String, DateTime> _loadedAt = {};
  Future<void>? _sharing;

  CommunityPlays? of(String communityId) => _playsByCommunityId[communityId];

  /// Who is the one to beat at a game, null when nobody wins often enough.
  GameChampion? championOf(String communityId, String gameName) =>
      of(communityId)?.champions[championKeyOf(gameName)];

  /// The games that somebody is the one to beat at.
  List<GameChampion> crownsOf(String communityId, String userId) =>
      (of(communityId)?.champions.values ?? const <GameChampion>[])
          .where((champion) => champion.user.id == userId)
          .toSet()
          .sortedBy((champion) => championKeyOf(champion.gameName));

  /// The crowns of all years in one community, sorted by name.
  List<GameChampion> crownsOfAllYears(String communityId, String userId) => [
        for (final champions
            in of(communityId)?.championsByYear.values ?? const <Map<String, GameChampion>>[])
          ...champions.values.where((champion) => champion.user.id == userId).toSet(),
      ].sortedBy((champion) => championKeyOf(champion.gameName));

  /// The crowns of all years in all communities of the user, a game counts once a year.
  List<GameChampion> allCrownsOf(String userId) => {
        for (final community in _communityStore.communities)
          for (final champion in crownsOfAllYears(community.id, userId))
            (champion.year, championKeyOf(champion.gameName)): champion,
      }.values.sortedBy((champion) => championKeyOf(champion.gameName));

  /// The plays of the community where the [champion] has the crown.
  List<SharedPlay> playsAround(GameChampion champion) =>
      _playsByCommunityId.values
          .firstWhereOrNull((plays) =>
              plays.championsByYear[champion.year]?.values
                  .any((other) => identical(other, champion)) ??
              false)
          ?.plays ??
      const [];

  String? photoOf(String gameName, {String? gameId, String? playPhoto}) =>
      _communityStore.photoOf(gameName, gameId: gameId, playPhoto: playPhoto);

  /// The plays that the user can see in all of their communities.
  Iterable<SharedPlay> get allPlays => _communityStore.communities
      .expand((community) => _playsByCommunityId[community.id]?.plays ?? const <SharedPlay>[]);

  bool get isLoaded => _communityStore.communities
      .any((community) => _playsByCommunityId.containsKey(community.id));

  /// Nobody waits for this, so it stays silent without a connection. What others have played in
  /// the meantime would otherwise only show up after the app has been closed.
  Future<void> refreshIfOld(String communityId) async {
    final loadedAt = _loadedAt[communityId];
    if (loadedAt == null || DateTime.now().difference(loadedAt) < maxAge) {
      return;
    }

    try {
      await load(communityId);
    } on CommunityException catch (e) {
      Fimber.d('Community plays: $e');
    }
  }

  Future<void> load(String communityId) async {
    _loadedAt[communityId] = DateTime.now();
    await share();
    final json = await _client.call('community_plays', {'p_community': communityId}) as Json;
    final plays = (json['plays'] as List<dynamic>)
        .map((play) => SharedPlay.fromJson(play as Json))
        .toList();
    runInAction(() => _playsByCommunityId[communityId] = CommunityPlays(
          isShared: json['is_shared'] as bool? ?? false,
          plays: plays,
          championsByYear: calculateChampionsByYear(plays),
        ));
  }

  Future<void> loadAll() async {
    if (!_communityStore.isLoaded) {
      await _communityStore.refresh();
    }
    for (final community in _communityStore.communities.toList()) {
      await load(community.id);
    }
  }

  /// Null until it is known.
  PlaysSharing? sharingOf(String communityId) {
    final plays = of(communityId);
    if (plays == null) {
      return null;
    }

    return !plays.isShared
        ? PlaysSharing.nothing
        : _communityStore.community(communityId)?.sharesAllPlays ?? false
            ? PlaysSharing.all
            : PlaysSharing.withMembers;
  }

  Future<void> setSharing(String communityId, PlaysSharing sharing) async {
    // Whoever shares less is safe first
    if (_communityStore.community(communityId)?.canShareAllPlays ?? false) {
      await _communityStore.setSharesAllPlays(
        communityId,
        isShared: sharing == PlaysSharing.all,
      );
    }
    await _client.call('set_shares_plays', {
      'p_community': communityId,
      'p_shares': sharing != PlaysSharing.nothing,
    });
    await load(communityId);
  }

  // ------------------------------------------------------------------ who is who

  Player? playerOf(CommunityUser user) => _playersStore.playersById[_playerIds[user.id]];

  /// Null when the player isn't linked to an account.
  String? userIdOf(Player player) => _userIdsByPlayerId[player.id];

  String? gameNameOf(Playthrough playthrough) =>
      _boardGamesStore.allBoardGamesMap[playthrough.boardGameId]?.name;

  List<Player> get players => _playersStore.activePlayers;

  /// A player of this phone with the same name as [user].
  Player? suggestedPlayerOf(CommunityUser user) {
    String simplify(String name) => name.toLowerCase().replaceAll(RegExp(r'\s'), '');
    final names = {simplify(user.username), simplify(user.name)};
    bool isSame(String? name) => name != null && names.contains(simplify(name));
    return players.firstWhereOrNull(
      (player) =>
          (isSame(player.name) || isSame(player.bggName)) &&
          !_userIdsByPlayerId.containsKey(player.id),
    );
  }

  /// Members of the community, the user included, who are no player of this phone yet.
  List<CommunityUser> unknownMembersOf(String communityId) =>
      (_communityStore.community(communityId)?.members ?? const <CommunityUser>[])
          .where((member) => playerOf(member) == null)
          .toList();

  /// Whether the user has already said "not now" about all of the [members].
  bool isSetupHidden(String communityId, List<CommunityUser> members) {
    final hiddenIds = _extrasStore.hiddenSetups[communityId] ?? const <String>[];
    return members.every((member) => hiddenIds.contains(member.id));
  }

  Future<void> hideSetup(String communityId, List<CommunityUser> members) =>
      _extrasStore.hideSetup(communityId, members.map((member) => member.id).toList());

  /// For users who aren't a player on their own phone yet.
  Future<void> createMe() async {
    final player = Player(id: const Uuid().v4(), name: _communityStore.me!.name);
    final result = await _playersStore.createOrUpdatePlayer(player);
    if (result.isSuccess) {
      await _extrasStore.setMyPlayerId(player.id);
    }
  }

  Future<void> link(CommunityUser user, Player? player) async {
    if (user.id == _client.userId) {
      await _extrasStore.setMyPlayerId(player?.id);
    } else {
      await _extrasStore.setCommunityPlayer(user.id, player?.id);
    }
  }

  /// Changes how the user is called, on this phone and for the communities.
  Future<void> rename(String name) async {
    // The part that can fail comes first
    if (_communityStore.me != null) {
      await _communityStore.setDisplayName(name);
    }
    final player = _playersStore.playersById[_extrasStore.myPlayerId];
    if (player != null) {
      await _playersStore.createOrUpdatePlayer(player.copyWith(name: name));
    }
  }

  Map<String, String> get _playerIds => {
        ..._extrasStore.communityPlayers,
        if (_client.userId != null && _extrasStore.myPlayerId != null)
          _client.userId!: _extrasStore.myPlayerId!,
      };

  Map<String, String> get _userIdsByPlayerId =>
      {for (final entry in _playerIds.entries) entry.value: entry.key};

  // ------------------------------------------------------------------ my history

  static const String _hiddenImportKey = 'history';

  late final Computed<List<SharedPlay>> _playsToImport = Computed(() {
    // Read first, so that it's calculated again when they arrive after signing in
    final plays = allPlays.toList();
    final userId = _client.userId;
    return userId == null || plays.isEmpty
        ? const []
        : findPlaysToImport(
            plays: plays,
            userId: userId,
            importedIds: _extrasStore.importedPlays.values.toSet(),
            importedPlaythroughIds: _extrasStore.importedPlays.keys.toSet(),
            playthroughs: _playthroughsStore.finishedPlaythroughs,
            boardGamesById: _boardGamesStore.allBoardGamesMap,
            replacedGames: _extrasStore.replacedGames,
          );
  });

  /// Plays with the user that others have recorded, and that aren't on this phone.
  List<SharedPlay> get playsToImport => _playsToImport.value;

  /// Whether the user has said "not now" about all of them.
  bool get isImportHidden {
    final hiddenIds = _extrasStore.hiddenSetups[_hiddenImportKey] ?? const <String>[];
    return playsToImport.every((play) => hiddenIds.contains(play.id));
  }

  Future<void> hideImport() => _extrasStore.hideSetup(
        _hiddenImportKey,
        playsToImport.map((play) => play.id).toList(),
      );

  /// Names of the members in the [plays] who become players of this phone.
  List<String> newPlayersIn(List<SharedPlay> plays) => plays
      .expand((play) => play.players)
      .map((player) => player.user)
      .nonNulls
      .where((user) => playerOf(user) == null && suggestedPlayerOf(user) == null)
      .map((user) => (_communityStore.user(user.id) ?? user).name)
      .toSet()
      .sorted((name, other) => name.compareTo(other));

  /// Copies the [plays] to this phone. Returns the number of plays that couldn't be added.
  Future<int> importPlays(List<SharedPlay> plays, {void Function(int added)? onProgress}) async {
    final sharedIds = <String, String>{};
    final firstPlayerIds = <String, String>{};
    try {
      for (final play in plays) {
        final boardGame = await _findOrCreateGame(play);
        final players = <Player>[];
        final scores = <String, PlayerScore>{};
        var numberOfOthers = 0;
        for (final sharedPlayer in play.players) {
          final user = sharedPlayer.user;
          final player = user == null
              ? await _otherPlayer(++numberOfOthers)
              : await _findOrCreatePlayer(user);
          players.add(player);
          scores[player.id] = PlayerScore(
            player: player,
            score: scoreFromSharedPlay(
              sharedPlayer,
              id: const Uuid().v4(),
              playerId: player.id,
              boardGameId: boardGame.id,
              isCoop: play.isCoop,
            ),
          );
        }

        // Two members may be the same player on this phone
        final playthrough = scores.length == players.length
            ? await _playthroughsStore.createPlaythrough(
                boardGame.id,
                players,
                scores,
                play.playedAt,
                play.duration,
              )
            : null;
        if (playthrough != null) {
          sharedIds[playthrough.id] = play.id;
          final firstPlayer = play.players.indexWhere((player) => player.isFirst);
          if (firstPlayer >= 0) {
            firstPlayerIds[playthrough.id] = players[firstPlayer].id;
          }
          onProgress?.call(sharedIds.length);
        }
      }
    } finally {
      // Otherwise the ones that made it would be offered again
      await _extrasStore.addImportedPlays(sharedIds, firstPlayerIds);
    }

    return plays.length - sharedIds.length;
  }

  Future<BoardGameDetails> _findOrCreateGame(SharedPlay play) async {
    final gamesById = _boardGamesStore.allBoardGamesMap;
    final knownGame = gamesById[_extrasStore.replacedGames[play.gameId]] ??
        gamesById[play.gameId] ??
        // Games created by hand have another id on every phone
        gamesById.values
            .where((game) => normalizeName(game.name) == normalizeName(play.gameName))
            .sortedBy<num>((game) => game.isInAnyCollection ? 0 : 1)
            .firstOrNull;
    if (knownGame?.settings != null) {
      return knownGame!;
    }

    final sharedGame = boardGameFromSharedPlay(play);
    final boardGame = knownGame?.copyWith(settings: sharedGame.settings) ?? sharedGame;
    await _boardGamesStore.addOrUpdateBoardGame(boardGame);
    return boardGame;
  }

  Future<Player> _findOrCreatePlayer(CommunityUser user) async {
    final knownPlayer = playerOf(user);
    if (knownPlayer != null) {
      return knownPlayer;
    }

    final player = suggestedPlayerOf(user) ??
        Player(id: const Uuid().v4(), name: (_communityStore.user(user.id) ?? user).name);
    await _addPlayer(player);
    await link(user, player);
    return player;
  }

  /// Only the members have a name, the others are numbered.
  Future<Player> _otherPlayer(int number) async {
    final player = Player(
      id: 'community-other-$number',
      name: number == 1
          ? AppText.playDetailsOtherPlayer
          : '${AppText.playDetailsOtherPlayer} $number',
    );
    return _playersStore.playersById[player.id] ?? await _addPlayer(player);
  }

  Future<Player> _addPlayer(Player player) async {
    if (!_playersStore.playersById.containsKey(player.id)) {
      await _playersStore.createOrUpdatePlayer(player);
    }
    return player;
  }

  // ------------------------------------------------------------------ sharing

  /// Sends the plays with other members, but only when something has changed.
  Future<void> share() => _sharing ??= _share().whenComplete(() => _sharing = null);

  Future<void> _share() async {
    final userId = _client.userId;
    // Without any plays they just haven't been read from the phone yet
    if (userId == null || _playthroughsStore.playthroughs.isEmpty || _scoresStore.scores.isEmpty) {
      return;
    }

    if (!_communityStore.isLoaded) {
      // It isn't known yet which plays to share
      await _communityStore.refresh();
    }
    final isEverything =
        _communityStore.communities.any((community) => community.sharesAllPlays ?? false);
    final file = File(await _fileService.createDocumentsFilePath(_fileName));
    final lastShared = file.existsSync() ? await file.readAsString() : '';
    final hasSharedBefore = lastShared.startsWith(userId);
    if (_extrasStore.communityPlayers.isEmpty && !hasSharedBefore && !isEverything) {
      return;
    }

    final plays = createSharedPlays(
      myUserId: userId,
      userIdsByPlayerId: _userIdsByPlayerId,
      playthroughs: _playthroughsStore.finishedPlaythroughs,
      scores: _scoresStore.scores,
      boardGamesById: _boardGamesStore.allBoardGamesMap,
      firstPlayerIds: _extrasStore.firstPlayerIds,
      isEverything: isEverything,
      importedIds: _extrasStore.importedPlays.keys.toSet(),
    );
    final fingerprint = '$userId ${_fingerprintOf(jsonEncode(plays))}';
    if (fingerprint != lastShared) {
      await _client.call('share_plays', {'p_plays': plays});
      await file.writeAsString(fingerprint, flush: true);
    }
  }

  /// FNV-1a. The hash code of a string isn't the same after an update of the app.
  String _fingerprintOf(String text) {
    var hash = 0xcbf29ce484222325;
    for (final unit in text.codeUnits) {
      hash = (hash ^ unit) * 0x100000001b3;
    }

    return '${text.length}-${hash.toRadixString(16)}';
  }
}
