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
    myCommunityUserId = () => _client.userId;
    _communityStore.onSignedOut.add(() {
      _loadedAt.clear();
      runInAction(() => _playsByCommunityId.clear());
    });
  }

  /// The server has kept the names, notes and expansions as well.
  static const String _detailsMark = ' details';

  // Text files are left out of the backups
  static const String _fileName = 'community_shared_plays.txt';

  @visibleForTesting
  static Duration maxAge = const Duration(seconds: 30);

  static const Duration _checkInterval = Duration(minutes: 15);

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

  /// Whether the server has a place for names, notes and expansions. Null until it is known.
  bool? _hasDetails;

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
    var json = await _client.call('community_plays', {'p_community': communityId}) as Json;
    if ((json['has_details'] as bool? ?? false) && _hasDetails == false) {
      // It has learned about them since the plays were sent
      _hasDetails = true;
      await share();
      json = await _client.call('community_plays', {'p_community': communityId}) as Json;
    }
    final plays = (json['plays'] as List<dynamic>)
        .map((play) => SharedPlay.fromJson(play as Json))
        .toList();
    runInAction(() => _playsByCommunityId[communityId] = CommunityPlays(
          isShared: json['is_shared'] as bool? ?? false,
          plays: plays,
          championsByYear: calculateChampionsByYear(plays),
        ));
    await _quietlyUpdateCopies();
  }

  /// Looks for plays to import and for corrections, but not all the time.
  Future<void> loadAllIfOld() async {
    final hasNews = _communityStore.communities.any((community) {
      final loadedAt = _loadedAt[community.id];
      return loadedAt == null || DateTime.now().difference(loadedAt) > _checkInterval;
    });
    if (!_communityStore.isLoaded || hasNews) {
      await loadAll();
    }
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

  /// A player of this phone, who isn't anybody's account yet.
  Future<Player> createPlayer(String name) =>
      _addPlayer(Player(id: const Uuid().v4(), name: name));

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
      .map((player) => switch (player.user) {
            final user? => playerOf(user) == null && suggestedPlayerOf(user) == null
                ? (_communityStore.user(user.id) ?? user).name
                : null,
            _ => _guestOnThisPhone(player.guestName) == null ? player.guestName : null,
          })
      .nonNulls
      .toSet()
      .sorted((name, other) => name.compareTo(other));

  /// Why plays couldn't be saved on this phone.
  Object? get importError => _playthroughsStore.lastError;

  /// Copies the [plays] to this phone. Returns the number of plays that couldn't be added.
  Future<int> importPlays(List<SharedPlay> plays, {void Function(int added)? onProgress}) async {
    final sharedIds = <String, String>{};
    final firstPlayerIds = <String, String>{};
    final versions = <String, String>{};
    final expansionIds = <String, List<String>>{};
    try {
      for (final play in plays) {
        final boardGame = await _findOrCreateGame(play);
        final players = await _findOrCreatePlayers(play);
        final scores = <String, PlayerScore>{};
        for (final (index, player) in players.indexed) {
          scores[player.id] = PlayerScore(
            player: player,
            score: scoreFromSharedPlay(
              play.players[index],
              id: const Uuid().v4(),
              playerId: player.id,
              boardGameId: boardGame.id,
              isCoop: play.isCoop,
            ),
          );
        }

        final playthrough = await _playthroughsStore.createPlaythrough(
          boardGame.id,
          players,
          scores,
          play.playedAt,
          play.duration,
          notes: notesFromSharedPlay(play),
        );
        if (playthrough != null) {
          sharedIds[playthrough.id] = play.id;
          versions[playthrough.id] = sharedPlayVersionOf(play);
          final ids = await _findOrCreateExpansions(play);
          if (ids.isNotEmpty) {
            expansionIds[playthrough.id] = ids;
          }
          final firstPlayer = play.players.indexWhere((player) => player.isFirst);
          if (firstPlayer >= 0) {
            firstPlayerIds[playthrough.id] = players[firstPlayer].id;
          }
          onProgress?.call(sharedIds.length);
        }
      }
    } finally {
      // Otherwise the ones that made it would be offered again
      await _extrasStore.addImportedPlays(
        sharedIds,
        firstPlayerIds,
        versions: versions,
        expansionIds: expansionIds,
      );
    }

    return plays.length - sharedIds.length;
  }

  /// Called for every play that was corrected by its recorder, and on this phone as well.
  final List<void Function(SharedPlay play)> onCorrected = [];

  Future<void>? _updating;

  Future<void> _quietlyUpdateCopies() async {
    // With only some of the communities the names of their members would come and go
    if (_extrasStore.importedPlays.isEmpty ||
        !_communityStore.communities
            .every((community) => _playsByCommunityId.containsKey(community.id))) {
      return;
    }

    try {
      await (_updating ??= _updateCopies().whenComplete(() => _updating = null));
    } catch (e, stack) {
      // It's tried again with the next plays
      Fimber.e('Copies of shared plays', ex: e, stacktrace: stack);
    }
  }

  /// Repeats the corrections of the recorders on the copies. What the user has changed on a copy
  /// stays until then, and their own notes stay forever.
  Future<void> _updateCopies() async {
    final playsById = <String, SharedPlay>{};
    for (final play in allPlays) {
      final knownPlay = playsById[play.id];
      if (knownPlay == null || knownPlay.numberOfMembers < play.numberOfMembers) {
        playsById[play.id] = play;
      }
    }
    final playthroughsById = {
      for (final playthrough in _playthroughsStore.finishedPlaythroughs)
        playthrough.id: playthrough,
    };

    for (final MapEntry(key: copyId, value: sharedId)
        in Map.of(_extrasStore.importedPlays).entries) {
      final copy = playthroughsById[copyId];
      final play = playsById[sharedId];
      final oldVersion = _extrasStore.importedVersions[copyId];
      // Either of them may have been deleted since
      if (copy == null || play == null || oldVersion == sharedPlayVersionOf(play)) {
        continue;
      }

      if (await _updateCopy(copy, play, oldVersion) && oldVersion != null) {
        for (final listener in onCorrected) {
          listener(play);
        }
      }
    }
  }

  /// Returns whether there was anything to correct, somebody may just have left the community.
  Future<bool> _updateCopy(Playthrough copy, SharedPlay play, String? oldVersion) async {
    // The user may have moved the copy to another edition of the game
    final boardGameId = oldVersion == null || isSameGame(oldVersion, play)
        ? copy.boardGameId
        : (await _findOrCreateGame(play)).id;
    final players = await _findOrCreatePlayers(play, copy: copy);
    final oldScores = {
      for (final score in _scoresStore.scores)
        if (score.playthroughId == copy.id) score.playerId: score,
    };
    final scores = [
      for (final (index, player) in players.indexed)
        scoreFromSharedPlay(
          play.players[index],
          id: oldScores[player.id]?.id ?? const Uuid().v4(),
          playerId: player.id,
          boardGameId: boardGameId,
          playthroughId: copy.id,
          isCoop: play.isCoop,
        ),
    ];
    for (final score in scores) {
      await _scoresStore.addOrUpdateScore(score);
    }
    final correctedCopy = copy.copyWith(
      boardGameId: boardGameId,
      playerIds: players.map((player) => player.id).toList(),
      scoreIds: scores.map((score) => score.id).toList(),
      startDate: play.playedAt,
      endDate: play.playedAt.add(play.duration),
      notes: play.notes == null
          ? copy.notes
          : [
              ...notesFromSharedPlay(play),
              ...?copy.notes?.where((note) => !isSharedNote(note)),
            ],
    );
    if (!await _playthroughsStore.updatePlaythrough(correctedCopy)) {
      return false;
    }

    final scoreIds = scores.map((score) => score.id).toSet();
    for (final score in oldScores.values) {
      if (!scoreIds.contains(score.id)) {
        await _scoresStore.deleteScore(score.id);
      }
    }
    final firstPlayer = play.players.indexWhere((player) => player.isFirst);
    final expansionIds = await _findOrCreateExpansions(play);
    final hasChanged = correctedCopy != copy ||
        scores.any((score) => oldScores[score.playerId] != score) ||
        (expansionIds.isNotEmpty &&
            !const DeepCollectionEquality.unordered()
                .equals(expansionIds, _extrasStore.expansionIds[copy.id]));
    await _extrasStore.addImportedPlays(
      {copy.id: play.id},
      {if (firstPlayer >= 0) copy.id: players[firstPlayer].id},
      versions: {copy.id: sharedPlayVersionOf(play)},
      expansionIds: {if (expansionIds.isNotEmpty) copy.id: expansionIds},
    );
    return hasChanged;
  }

  /// In the order of the [play]. The ones of the [copy] stay the same people, even when the
  /// server doesn't tell their names any more.
  ///
  /// Nobody plays twice: when two of them are the same player on this phone, one was linked to
  /// the wrong player, and gets a player of their own.
  Future<List<Player>> _findOrCreatePlayers(SharedPlay play, {Playthrough? copy}) async {
    final knownIds = copy?.playerIds.length == play.players.length ? copy!.playerIds : null;
    final players = <int, Player>{};
    bool isTaken(Player player) => players.values.any((other) => other.id == player.id);

    // The user knows best who they are, and the names of guests say the least
    final myId = _client.userId;
    final indexes = List.generate(play.players.length, (index) => index)
        .sortedBy<num>((index) => switch (play.players[index].user?.id) {
              null => 2,
              final id when id == myId => 0,
              _ => 1,
            });
    var numberOfOthers = 0;
    for (final index in indexes) {
      final sharedPlayer = play.players[index];
      if (sharedPlayer.user case final user?) {
        final player = await _findOrCreatePlayer(user);
        players[index] = isTaken(player) ? await _createPlayer(user) : player;
        continue;
      }

      final knownPlayer = knownIds == null ? null : _playersStore.playersById[knownIds[index]];
      final knownUserId = knownPlayer == null ? null : userIdOf(knownPlayer);
      final hasLeft = knownUserId != null &&
          (sharedPlayer.guestName == null || !_isMemberSomewhere(knownUserId));
      final isOther = knownPlayer?.id.startsWith(_otherPlayerId) ?? false;
      if (knownPlayer != null &&
          !isTaken(knownPlayer) &&
          (hasLeft || (sharedPlayer.guestName == null && !isOther))) {
        players[index] = knownPlayer;
        continue;
      }

      final name = sharedPlayer.guestName;
      final guest = _guestOnThisPhone(name);
      players[index] = name == null || (guest != null && isTaken(guest))
          ? await _otherPlayer(++numberOfOthers)
          : guest ?? await _addPlayer(Player(id: const Uuid().v4(), name: name));
    }

    return [for (var index = 0; index < play.players.length; index++) players[index]!];
  }

  bool _isMemberSomewhere(String userId) => _communityStore.communities
      .any((community) => community.members.any((member) => member.id == userId));

  Player? _guestOnThisPhone(String? name) => name == null
      ? null
      : players
          .where((player) => normalizeName(player.name ?? '') == normalizeName(name))
          // Rather somebody without an account, as the others would be known
          .sortedBy<num>((player) => userIdOf(player) == null ? 0 : 1)
          .firstOrNull;

  Future<List<String>> _findOrCreateExpansions(SharedPlay play) async {
    final ids = <String>[];
    for (final expansion in play.expansions ?? const <SharedPlayDetail>[]) {
      final gamesById = _boardGamesStore.allBoardGamesMap;
      final knownExpansion = gamesById[_extrasStore.replacedGames[expansion.id]] ??
          gamesById[expansion.id] ??
          gamesById.values.firstWhereOrNull(
            (game) => normalizeName(game.name) == normalizeName(expansion.text),
          );
      if (knownExpansion == null) {
        await _boardGamesStore.addOrUpdateBoardGame(
          BoardGameDetails(id: expansion.id, name: expansion.text, isExpansion: true),
        );
      }
      ids.add(knownExpansion?.id ?? expansion.id);
    }

    return ids;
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

  /// Everybody at a table as players of this phone, with new ones for whoever isn't known yet.
  Future<List<Player>> playersAt(GameTable table) async => [
        for (final user in table.withStatus(TablePlayerStatus.joined))
          await _findOrCreatePlayer(user),
      ];

  static const Duration _beforeTable = Duration(hours: 4);
  static const Duration _afterTable = Duration(hours: 12);

  /// The table where the user plays the game now, or else null.
  GameTable? tableNow(BoardGameDetails game) {
    final myId = _communityStore.me?.id;
    final now = DateTime.now();
    final name = normalizeName(game.name);
    return _communityStore.tables
        .where((table) =>
            !table.isCancelled &&
            table.statusOf(myId) == TablePlayerStatus.joined &&
            now.isAfter(table.startsAt.subtract(_beforeTable)) &&
            now.isBefore(table.startsAt.add(_afterTable)) &&
            (table.gameId == game.id || normalizeName(table.gameName) == name))
        .sortedBy<num>((table) => table.startsAt.difference(now).abs().inMinutes)
        .firstOrNull;
  }

  /// Makes the [game] of a community known on this phone, so that it can be played.
  ///
  /// It isn't added to any collection. How it is scored comes from the plays of the others.
  Future<BoardGameDetails> gameToPlay(CommunityGame game) async {
    final name = normalizeName(game.name);
    final gamesById = _boardGamesStore.allBoardGamesMap;
    final knownGame = [
      for (final id in {game.id, ...game.ids}) ...[
        gamesById[_extrasStore.replacedGames[id]],
        gamesById[id],
      ],
    ].nonNulls.firstOrNull ??
        gamesById.values
            .where((other) => normalizeName(other.name) == name)
            .sortedBy<num>((other) => other.isInAnyCollection ? 0 : 1)
            .firstOrNull;
    if (knownGame?.settings != null) {
      return knownGame!;
    }

    final plays = allPlays.where((play) => normalizeName(play.gameName) == name).toList();
    final settings = plays.isEmpty
        ? null
        : boardGameFromSharedPlay(
            plays.first,
            isLowest: plays.where((play) => play.isLowest).length * 2 > plays.length,
          ).settings;
    if (knownGame != null && settings == null) {
      return knownGame;
    }

    final boardGame = knownGame?.copyWith(settings: settings) ??
        BoardGameDetails(
          id: game.id.isEmpty ? const Uuid().v4() : game.id,
          isCreatedByUser: game.id.isEmpty,
          name: game.name,
          thumbnailUrl: game.imageUrl,
          minPlayers: game.minPlayers,
          maxPlayers: game.maxPlayers,
          maxPlaytime: game.minutes,
          isExpansion: game.isExpansion,
          settings: settings,
        );
    await _boardGamesStore.addOrUpdateBoardGame(boardGame);
    return boardGame;
  }

  Future<Player> _findOrCreatePlayer(CommunityUser user) async {
    final knownPlayer = playerOf(user);
    if (knownPlayer != null) {
      return knownPlayer;
    }

    final suggestedPlayer = suggestedPlayerOf(user);
    if (suggestedPlayer == null) {
      return _createPlayer(user);
    }

    await link(user, suggestedPlayer);
    return suggestedPlayer;
  }

  Future<Player> _createPlayer(CommunityUser user) async {
    final player =
        Player(id: const Uuid().v4(), name: (_communityStore.user(user.id) ?? user).name);
    await _addPlayer(player);
    await link(user, player);
    return player;
  }

  static const String _otherPlayerId = 'community-other-';

  /// For members who don't share their plays.
  Future<Player> _otherPlayer(int number) async {
    final player = Player(
      id: '$_otherPlayerId$number',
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
    _hasDetails ??= lastShared.endsWith(_detailsMark);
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
      namesByPlayerId: {
        for (final player in _playersStore.playersById.values)
          if (!player.id.startsWith(_otherPlayerId)) player.id: player.name ?? '',
      },
      expansionIds: _extrasStore.expansionIds,
    );
    final fingerprint =
        '$userId ${_fingerprintOf(jsonEncode(plays))}${_hasDetails! ? _detailsMark : ''}';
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
