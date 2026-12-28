import 'dart:async';

import 'package:injectable/injectable.dart';
import 'package:mobx/mobx.dart';

import '../models/community/community_models.dart';
import '../services/bgg_token_service.dart';
import '../services/community_client.dart';
import 'community_store.dart';

/// Lets the owner of a community share the BGG token of the app with its members, so that they
/// don't need one of their own.
@singleton
class CommunityTokenStore {
  CommunityTokenStore(this._client, this._communityStore, this._tokenService) {
    _communityStore.onRefreshed.add(() => _load());
    _communityStore.onSignedOut.add(() {
      runInAction(() => _tokens.clear());
      unawaited(_tokenService.saveShared(''));
    });
  }

  final CommunityClient _client;
  final CommunityStore _communityStore;
  final BggTokenService _tokenService;

  /// By the id of the community.
  final ObservableMap<String, String> _tokens = ObservableMap();

  /// The communities that the user can share a token with.
  List<Community> get ownCommunities {
    final myId = _communityStore.me?.id;
    return _communityStore.communities
        .where((community) => community.ownerId == myId)
        .toList();
  }

  bool isShared(String communityId) => _tokens.containsKey(communityId);

  Future<void> setShared(String communityId, {required bool isShared}) =>
      _share([communityId], isShared ? _tokenService.token : null);

  /// Saves the token of the user, and passes it on wherever the old one was shared.
  Future<void> changeToken(String token) async {
    await _tokenService.save(token);
    final newToken = _tokenService.ownToken;
    await _share(
      [
        for (final community in ownCommunities)
          if (isShared(community.id)) community.id,
      ],
      newToken.isEmpty ? null : newToken,
    );
  }

  Future<void> _share(List<String> communityIds, String? token) async {
    for (final id in communityIds) {
      await _client.call('share_token', {'p_community': id, 'p_token': token});
    }
    if (communityIds.isNotEmpty) {
      await _load();
    }
  }

  Future<void> _load() async {
    final List<Json> rows;
    try {
      rows = await _client.select('community_tokens', {
        'select': 'community_id,token',
        'order': 'community_id',
      });
    } on CommunityException {
      // The token from before still works, and the rest of the community doesn't need it
      return;
    }

    runInAction(() => _tokens
      ..clear()
      ..addAll({
        for (final row in rows) row['community_id'] as String: row['token'] as String,
      }));
    await _tokenService.saveShared(_tokens.values.firstOrNull ?? '');
  }
}
