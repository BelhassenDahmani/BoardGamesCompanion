import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:collection/collection.dart';
import 'package:fimber/fimber.dart';
import 'package:flutter/foundation.dart';
import 'package:injectable/injectable.dart';
import 'package:mobx/mobx.dart';

import '../common/constants.dart';
import '../extensions/string_extensions.dart';
import '../models/community/community_models.dart';
import '../models/hive/player.dart';
import '../services/community_client.dart';
import '../services/file_service.dart';
import '../utilities/picture_shrinker.dart';
import 'community_store.dart';
import 'player_extras_store.dart';
import 'players_store.dart';
import 'playthroughs_store.dart';

/// The photo that another member has of a player, for whoever has none here. Set by the store below.
Uint8List? Function({String? userId, String? name}) sharedPhotoOf = ({userId, name}) => null;

/// Whether this phone has a photo of the [player].
bool hasPhotoOnThisPhone(Player player) =>
    player.avatarImageUri.isNotEmpty &&
    player.avatarImageUri != Constants.defaultAvatartAssetsPath;

/// Gives the members the photos of the players in the shared plays, and shows the ones of others.
///
/// The server only shows them to whoever may see the plays as well.
@singleton
class PlayerPhotosStore {
  PlayerPhotosStore(
    this._client,
    this._communityStore,
    this._playersStore,
    this._playthroughsStore,
    this._extrasStore,
    this._fileService,
  ) {
    sharedPhotoOf = _sharedPhotoOf;
    // Neither of them should keep anybody waiting
    _communityStore.onRefreshed.add(() async => unawaited(update()));
    _communityStore.onSignedOut.add(() {
      runInAction(() {
        _photos.clear();
        _idsByPlayer.clear();
      });
      unawaited(_forgetFiles());
    });
  }

  static const int _maxNumberOfPictures = 10;
  static const String _cacheDirectory = 'player_photos';

  // Text files are left out of the backups
  static const String _fileName = 'community_player_photos.txt';

  final CommunityClient _client;
  final CommunityStore _communityStore;
  final PlayersStore _playersStore;
  final PlaythroughsStore _playthroughsStore;
  final PlayerExtrasStore _extrasStore;
  final FileService _fileService;

  final ObservableMap<String, Uint8List> _photos = ObservableMap();

  /// By the account and by the name of the player.
  final ObservableMap<String, String> _idsByPlayer = ObservableMap();
  Future<void>? _updating;

  @visibleForTesting
  Future<String?> Function(Uint8List bytes) shrink = shrinkPicture;

  Uint8List? _sharedPhotoOf({String? userId, String? name}) =>
      _photos[_idsByPlayer[_userKey(userId)]] ??
      (name == null || name.trim().isEmpty ? null : _photos[_idsByPlayer[_nameKey(name)]]);

  String _userKey(String? userId) => 'user $userId';
  String _nameKey(String name) => 'name ${normalizeName(name)}';

  /// The photos are nice to have, so nobody needs to hear when it doesn't work.
  Future<void> update() => _updating ??= _update().whenComplete(() => _updating = null);

  Future<void> _update() async {
    if (!_client.isSignedIn || _communityStore.communities.isEmpty) {
      return;
    }

    try {
      await _load();
      await _share();
    } on Exception catch (e) {
      Fimber.d('Photos of players: $e');
    }
  }

  // ------------------------------------------------------------------ sharing

  /// The players of the plays that others can see, like when sharing the plays themselves.
  List<Player> get _playersToShare {
    final isEverything =
        _communityStore.communities.any((community) => community.sharesAllPlays ?? false);
    final memberIds = _extrasStore.communityPlayers.values.toSet();
    final playerIds = {
      for (final playthrough in _playthroughsStore.finishedPlaythroughs)
        if (isEverything || playthrough.playerIds.any(memberIds.contains))
          ...playthrough.playerIds,
    };
    return [
      for (final player in _playersStore.playersById.values)
        if (playerIds.contains(player.id) &&
            // The profile has its own
            player.id != _extrasStore.myPlayerId &&
            hasPhotoOnThisPhone(player))
          player,
    ];
  }

  Future<void> _share() async {
    // Without any plays they just haven't been read from the phone yet
    if (_playthroughsStore.playthroughs.isEmpty) {
      return;
    }

    final userId = _client.userId!;
    final file = File(await _fileService.createDocumentsFilePath(_fileName));
    final shared = await _readShared(file, userId);
    final userIds = {
      for (final entry in _extrasStore.communityPlayers.entries) entry.value: entry.key,
    };
    final players = _playersToShare;
    for (final player in players) {
      final mark = [player.avatarImageUri, player.name, userIds[player.id]].join('|');
      if (shared[player.id] == mark) {
        continue;
      }

      final photo = File(player.avatarImageUri);
      final picture = photo.existsSync() ? await shrink(await photo.readAsBytes()) : null;
      if (picture != null) {
        try {
          await _client.call('share_player_photo', {
            'p_key': player.id,
            'p_name': player.name ?? '',
            'p_user': userIds[player.id],
            'p_image': picture,
          });
        } on CommunityException catch (e) {
          if (e.code != 'invalid_picture') {
            rethrow;
          }
        }
      }
      // One that can't be read isn't worth another try either
      shared[player.id] = mark;
      await _writeShared(file, userId, shared);
    }

    final playerIds = players.map((player) => player.id).toSet();
    if (shared.keys.any((id) => !playerIds.contains(id))) {
      await _client.call('keep_player_photos', {'p_keys': playerIds.toList()});
      shared.removeWhere((id, _) => !playerIds.contains(id));
      await _writeShared(file, userId, shared);
    }
  }

  Future<Map<String, String>> _readShared(File file, String userId) async {
    if (file.existsSync()) {
      try {
        final json = jsonDecode(await file.readAsString()) as Json;
        if (json['user'] == userId) {
          return Map.of((json['photos'] as Json).cast<String, String>());
        }
      } on FormatException {
        // As if nothing had been shared
      }
    }

    return {};
  }

  Future<void> _writeShared(File file, String userId, Map<String, String> shared) =>
      file.writeAsString(jsonEncode({'user': userId, 'photos': shared}), flush: true);

  // ------------------------------------------------------------------ the ones of others

  Future<void> _load() async {
    final rows = await _client.select('player_photos', {
      'owner_id': 'neq.${_client.userId}',
      'select': 'id,name,user_id',
      'order': 'id',
    });
    final idsByPlayer = <String, String>{
      for (final row in rows) ...{
        _nameKey(row['name'] as String): row['id'] as String,
        if (row['user_id'] != null) _userKey(row['user_id'] as String): row['id'] as String,
      },
    };
    runInAction(() => _idsByPlayer
      ..clear()
      ..addAll(idsByPlayer));

    final missingIds = <String>[];
    for (final id in idsByPlayer.values.toSet().difference(_photos.keys.toSet())) {
      final file = await _cachedFile(id);
      if (file.existsSync()) {
        final bytes = await file.readAsBytes();
        runInAction(() => _photos[id] = bytes);
      } else {
        missingIds.add(id);
      }
    }
    for (final ids in missingIds.slices(_maxNumberOfPictures)) {
      final rows = await _client.select('player_photos', {
        'id': 'in.(${ids.join(',')})',
        'select': 'id,image',
      });
      for (final row in rows) {
        final id = row['id'] as String;
        final bytes = base64Decode(row['image'] as String);
        runInAction(() => _photos[id] = bytes);
        final file = await _cachedFile(id);
        await file.create(recursive: true);
        await file.writeAsBytes(bytes, flush: true);
      }
    }
  }

  Future<File> _cachedFile(String id) async =>
      File(await _fileService.createCacheFilePath('$_cacheDirectory/$id'));

  Future<void> _forgetFiles() async {
    final directory = Directory(await _fileService.createCacheFilePath(_cacheDirectory));
    if (directory.existsSync()) {
      await directory.delete(recursive: true);
    }
  }
}
