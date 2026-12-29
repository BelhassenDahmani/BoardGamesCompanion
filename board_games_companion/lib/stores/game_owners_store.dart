import 'package:flutter/foundation.dart';
import 'package:injectable/injectable.dart';
import 'package:mobx/mobx.dart';

import '../extensions/string_extensions.dart';
import '../models/community/community_models.dart';
import '../models/hive/board_game_details.dart';
import '../services/community_client.dart';
import 'community_store.dart';
import 'package:collection/collection.dart';
import 'player_extras_store.dart';
import 'players_store.dart';

@immutable
class GameOwner {
  const GameOwner({required this.id, required this.name});

  /// Of the player, or of the account when nobody has linked it to a player.
  final String id;
  final String name;

  @override
  bool operator ==(Object other) => other is GameOwner && other.id == id;

  @override
  int get hashCode => id.hashCode;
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
            GameOwner(id: player.id, name: player.name ?? ''),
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
        for (final player in _playersStore.activePlayers)
          if (player.id != _extrasStore.myPlayerId)
            GameOwner(id: player.id, name: player.name ?? ''),
      }.sortedBy((owner) => owner.name.toLowerCase());

  List<GameOwner> ownersOf(BoardGameDetails boardGame) => {
        for (final id in _extrasStore.gameOwners[boardGame.id] ?? const <String>[])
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
      return GameOwner(id: player.id, name: player.name ?? '');
    }

    return accountName == null ? null : GameOwner(id: id, name: accountName);
  }
}
