import 'package:flutter/foundation.dart';
import 'package:injectable/injectable.dart';
import 'package:mobx/mobx.dart';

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
  const GameOwner({required this.id, required this.name});

  /// Of the player, or of the account when nobody has linked it to a player.
  final String id;
  final String name;

  @override
  bool operator ==(Object other) => other is GameOwner && other.id == id;

  @override
  int get hashCode => id.hashCode;
}

/// Knows whose the games of friends are: what the user has said, and what friends share in the
/// communities.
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

  /// Whoever can be picked as an owner.
  List<Player> get players => _playersStore.activePlayers
      .where((player) => player.id != _extrasStore.myPlayerId)
      .toList()
    ..sort((player, otherPlayer) =>
        (player.name ?? '').toLowerCase().compareTo((otherPlayer.name ?? '').toLowerCase()));

  List<GameOwner> ownersOf(BoardGameDetails boardGame) {
    final myId = _communityStore.me?.id;
    return {
      for (final playerId in pickedOwnerIds(boardGame.id))
        if (_playersStore.playersById[playerId] case final player?)
          GameOwner(id: playerId, name: player.name ?? ''),
      for (final user in _sharedOwners.value[normalizeName(boardGame.name)] ??
          const <CommunityUser>{})
        if (user.id != myId) _ownerOf(user),
    }.toList();
  }

  List<String> pickedOwnerIds(String gameId) => _extrasStore.gameOwners[gameId] ?? const [];

  Future<void> setOwners(String gameId, List<String> playerIds) =>
      _extrasStore.setGameOwners(gameId, playerIds);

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

  GameOwner _ownerOf(CommunityUser user) {
    final playerId = _extrasStore.communityPlayers[user.id];
    final player = playerId == null ? null : _playersStore.playersById[playerId];
    return player == null
        ? GameOwner(id: user.id, name: user.name)
        : GameOwner(id: player.id, name: player.name ?? user.name);
  }
}
