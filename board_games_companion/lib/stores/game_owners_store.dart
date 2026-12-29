import 'package:collection/collection.dart';
import 'package:flutter/foundation.dart';
import 'package:injectable/injectable.dart';
import 'package:mobx/mobx.dart';

import '../common/app_text.dart';
import '../extensions/string_extensions.dart';
import '../models/community/community_models.dart';
import '../models/hive/board_game_details.dart';
import '../models/hive/player.dart';
import '../services/community_client.dart';
import 'community_store.dart';
import 'player_extras_store.dart';
import 'players_store.dart';

@immutable
class GameOwner {
  const GameOwner({required this.id, required this.name, this.player, this.pictureId});

  /// Of the player, or of the account when nobody has linked it to a player.
  final String id;
  final String name;

  /// Null when the user has no player for this account.
  final Player? player;

  /// The photo of the account.
  final String? pictureId;

  @override
  bool operator ==(Object other) => other is GameOwner && other.id == id;

  @override
  int get hashCode => id.hashCode;
}

/// A game that a friend has.
@immutable
class FriendGame {
  const FriendGame({
    required this.id,
    required this.name,
    this.imageUrl,
    this.minPlayers,
    this.maxPlayers,
    this.minutes,
    this.isExpansion = false,
    this.boardGame,
  });

  final String id;
  final String name;
  final String? imageUrl;
  final int? minPlayers;
  final int? maxPlayers;
  final int? minutes;
  final bool isExpansion;

  /// The same game on this phone.
  final BoardGameDetails? boardGame;

  bool get isMine => boardGame?.isOwned ?? false;

  bool isFor(int numberOfPlayers) =>
      minPlayers != null &&
      maxPlayers != null &&
      minPlayers! <= numberOfPlayers &&
      maxPlayers! >= numberOfPlayers;
}

/// Knows whose the games of friends are. Only the user decides that, what friends share in the
/// communities is just proposed.
@singleton
class GameOwnersStore {
  GameOwnersStore(this._extrasStore, this._playersStore, this._communityStore);

  final PlayerExtrasStore _extrasStore;
  final PlayersStore _playersStore;
  final CommunityStore _communityStore;

  late final Computed<Map<String, Set<CommunityUser>>> _sharedOwners = Computed(() {
    final owners = <String, Set<CommunityUser>>{};
    for (final community in _communityStore.communities) {
      for (final game in _communityStore.details(community.id)?.games ?? const <CommunityGame>[]) {
        owners.putIfAbsent(normalizeName(game.name), () => {}).addAll(game.owners);
      }
    }
    return owners;
  });

  /// Everybody but the user: the players of this phone, friends and members of the communities.
  List<GameOwner> get people => {
        for (final player in _playersStore.activePlayers)
          if (player.id != _extrasStore.myPlayerId)
            _ofPlayer(player),
        for (final user in [
          ..._communityStore.friends,
          for (final community in _communityStore.communities) ...community.members,
        ])
          if (user.id != _communityStore.me?.id)
            if (_resolve(user.id, user.name) case final owner?) owner,
      }.sortedBy((owner) => owner.name.toLowerCase());

  /// Adds an owner to the ones that the game already has.
  Future<void> addOwner(BoardGameDetails boardGame, GameOwner owner) =>
      setOwners(boardGame, {...ownersOf(boardGame), owner}.toList());

  /// Whoever can be picked as the owner of a game.
  List<GameOwner> candidatesFor(BoardGameDetails boardGame) => {
        ...ownersOf(boardGame),
        ...proposedOwnersOf(boardGame),
        ...people,
      }.sortedBy((owner) => owner.name.toLowerCase());

  /// The user, as the owner of their own games.
  GameOwner get me {
    final player = _playersStore.playersById[_extrasStore.myPlayerId];
    final user = _communityStore.me;
    return GameOwner(
      id: player?.id ?? user?.id ?? '',
      name: AppText.ownersYou,
      player: player,
      pictureId: user?.pictureId,
    );
  }

  GameOwner ofUser(CommunityUser user) => user.id == _communityStore.me?.id
      ? me
      : _resolve(user.id, user.name)!;

  GameOwner ofPlayer(Player player) =>
      player.id == _extrasStore.myPlayerId ? me : _ofPlayer(player);

  /// What the user noted and what the friend shares in the communities.
  List<FriendGame> gamesOf(GameOwner owner, Iterable<BoardGameDetails> boardGames) {
    final localGames = <String, BoardGameDetails>{};
    final games = <String, FriendGame>{};
    for (final boardGame in boardGames) {
      final name = normalizeName(boardGame.name);
      if (boardGame.isInAnyCollection || !localGames.containsKey(name)) {
        localGames[name] = boardGame;
      }
      if (ownersOf(boardGame).contains(owner)) {
        games[name] = _toFriendGame(boardGame);
      }
    }

    for (final community in _communityStore.communities) {
      for (final game in _communityStore.details(community.id)?.games ?? const <CommunityGame>[]) {
        final name = normalizeName(game.name);
        final boardGame = localGames[name];
        final isRefused = _extrasStore.refusedOwners[boardGame?.id]?.contains(owner.id) ?? false;
        if (!games.containsKey(name) &&
            !isRefused &&
            game.owners.any((user) => ofUser(user) == owner)) {
          games[name] = FriendGame(
            id: boardGame?.id ?? game.id,
            name: game.name,
            imageUrl: game.imageUrl ?? boardGame?.thumbnailUrl,
            minPlayers: game.minPlayers,
            maxPlayers: game.maxPlayers,
            minutes: game.minutes,
            isExpansion: game.isExpansion,
            boardGame: boardGame,
          );
        }
      }
    }

    return games.values.sortedBy((game) => game.name.toLowerCase());
  }

  FriendGame _toFriendGame(BoardGameDetails boardGame) => FriendGame(
        id: boardGame.id,
        name: boardGame.name,
        imageUrl: boardGame.thumbnailUrl,
        minPlayers: boardGame.minPlayers,
        maxPlayers: boardGame.maxPlayers,
        minutes: boardGame.maxPlaytime ?? boardGame.minPlaytime,
        isExpansion: boardGame.isExpansion ?? false,
        boardGame: boardGame,
      );

  /// Everybody who could bring the game to a table of the community, the user included.
  List<GameOwner> ownersAround(String communityId, String gameName, {String? gameId}) {
    final name = normalizeName(gameName);
    if (name.isEmpty) {
      return const [];
    }

    final games = (_communityStore.details(communityId)?.games ?? const <CommunityGame>[])
        .where((game) =>
            !game.isExpansion &&
            (normalizeName(game.name) == name ||
                (gameId != null && game.ids.contains(gameId))))
        .toList();
    return {
      if (_communityStore.isMyGame(gameName, gameId: gameId)) me,
      for (final user in games.expand((game) => game.owners)) ofUser(user),
      for (final id in {if (gameId != null) gameId, ...games.expand((game) => game.ids)})
        ..._ownersOf(id),
    }.toList();
  }

  List<GameOwner> ownersOf(BoardGameDetails boardGame) => _ownersOf(boardGame.id);

  List<GameOwner> _ownersOf(String boardGameId) => {
        for (final id in _extrasStore.gameOwners[boardGameId] ?? const <String>[])
          if (_resolve(id, _extrasStore.ownerNames[id]) case final owner?) owner,
      }.toList();

  /// Friends who share the game in a community, and whom the user hasn't said anything about.
  List<GameOwner> proposedOwnersOf(BoardGameDetails boardGame) {
    final myId = _communityStore.me?.id;
    final owners = ownersOf(boardGame);
    final refusedIds = _extrasStore.refusedOwners[boardGame.id] ?? const <String>[];
    return {
      for (final user in _sharedOwners.value[normalizeName(boardGame.name)] ??
          const <CommunityUser>{})
        if (user.id != myId)
          if (_resolve(user.id, user.name) case final owner?)
            if (!owners.contains(owner) && !refusedIds.contains(owner.id)) owner,
    }.toList();
  }

  Future<void> setOwners(BoardGameDetails boardGame, List<GameOwner> owners) =>
      _save({boardGame.id: owners});

  Future<void> acceptAll(Iterable<BoardGameDetails> boardGames) => _save({
        for (final boardGame in boardGames)
          if (proposedOwnersOf(boardGame).isNotEmpty)
            boardGame.id: [...ownersOf(boardGame), ...proposedOwnersOf(boardGame)],
      });

  Future<void> refuse(BoardGameDetails boardGame, GameOwner owner) =>
      _extrasStore.setRefusedOwners(boardGame.id, [
        ...?_extrasStore.refusedOwners[boardGame.id],
        owner.id,
      ]);

  Future<void> _save(Map<String, List<GameOwner>> owners) => _extrasStore.setGameOwners(
        {
          for (final entry in owners.entries)
            entry.key: [for (final owner in entry.value) owner.id],
        },
        names: {
          for (final owner in owners.values.expand((gameOwners) => gameOwners))
            if (!_playersStore.playersById.containsKey(owner.id)) owner.id: owner.name,
        },
      );

  /// Asks the communities once who owns what. Without internet there is just less to show.
  Future<void> load() async {
    if (!_communityStore.isSignedIn) {
      return;
    }

    try {
      for (final community in _communityStore.communities.toList()) {
        if (_communityStore.details(community.id) == null) {
          await _communityStore.loadCommunity(community.id);
        }
      }
    } on CommunityException {
      return;
    }
  }

  /// Accounts turn into players as soon as the user links them. Null when nobody knows them.
  GameOwner? _resolve(String id, String? accountName) {
    final playersById = _playersStore.playersById;
    final player = playersById[id] ?? playersById[_extrasStore.communityPlayers[id]];
    if (player != null) {
      return _ofPlayer(player);
    }

    final user = _communityStore.user(id);
    final name = user?.name ?? accountName;
    return name == null ? null : GameOwner(id: id, name: name, pictureId: user?.pictureId);
  }

  GameOwner _ofPlayer(Player player) {
    final userId = _extrasStore.communityPlayers.entries
        .firstWhereOrNull((entry) => entry.value == player.id)
        ?.key;
    return GameOwner(
      id: player.id,
      name: player.name ?? '',
      player: player,
      pictureId: userId == null ? null : _communityStore.user(userId)?.pictureId,
    );
  }
}
