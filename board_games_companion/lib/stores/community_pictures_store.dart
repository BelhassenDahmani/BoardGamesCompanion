import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:collection/collection.dart';
import 'package:fimber/fimber.dart';
import 'package:flutter/foundation.dart';
import 'package:injectable/injectable.dart';
import 'package:mobx/mobx.dart';

import '../common/constants.dart';
import '../models/community/community_models.dart';
import '../models/hive/player.dart';
import '../services/community_client.dart';
import '../services/file_service.dart';
import '../utilities/picture_shrinker.dart';
import 'community_store.dart';
import 'player_extras_store.dart';
import 'player_photos_store.dart';
import 'players_store.dart';

/// The photos of the users and the logos of the communities that were loaded so far, by their id.
final ObservableMap<String, Uint8List> communityPictures = ObservableMap();

/// What has become of the photo of the user.
enum PhotoStatus { none, sent, unreadable, failed, serverOutdated }

/// Null until it is known.
final Observable<PhotoStatus?> myPhotoStatus = Observable(null);

/// The photo on this phone of a member who is one of its players. Set by the store below.
String? Function(String userId) localPhotoOf = (_) => null;

/// The photo on the profile of a player who has an account. Set by the store below.
Uint8List? Function(Player player) accountPhotoOf = (_) => null;

/// Every photo of the [player] that didn't come from this phone, in the right order.
Uint8List? remotePhotoOf(Player player) =>
    accountPhotoOf(player) ??
    (hasPhotoOnThisPhone(player)
        ? null
        : sharedPhotoOf(userId: accountIdOf(player), name: player.name));

/// The account of a player, or the id of the player itself. Set by the store below.
String Function(Player player) accountIdOf = (player) => player.id;

/// Loads the pictures of the communities, and keeps the name and the photo of the user on the
/// server the same as on this phone, wherever they were changed.
@singleton
class CommunityPicturesStore {
  CommunityPicturesStore(
    this._client,
    this._communityStore,
    this._playersStore,
    this._extrasStore,
    this._fileService,
  ) {
    localPhotoOf = _localPhotoOf;
    accountPhotoOf = _accountPhotoOf;
    accountIdOf = _accountIdOf;
    _communityStore.onRefreshed.add(() async {
      await shareProfile();
      await _load();
    });
    _communityStore.onCommunityLoaded.add(() => _load());
    _communityStore.onSignedOut.add(() {
      runInAction(() => communityPictures.clear());
      unawaited(_forgetFiles());
    });
    reaction(
      (_) => (_me?.name, _me?.avatarFileName),
      (_) => unawaited(shareProfile()),
    );
  }

  static const int _maxNumberOfPictures = 10;
  static const String _cacheDirectory = 'community_pictures';

  // Text files are left out of the backups
  static const String _fileName = 'community_profile.txt';

  final CommunityClient _client;
  final CommunityStore _communityStore;
  final PlayersStore _playersStore;
  final PlayerExtrasStore _extrasStore;
  final FileService _fileService;

  /// Photos that were sent by an older version may never have arrived.
  static const int _version = 2;

  bool _isSharing = false;

  /// Not worth another try before the next start.
  String? _unreadablePhoto;

  @visibleForTesting
  Future<String?> Function(Uint8List bytes) shrink = shrinkPicture;

  Player? get _me => _playersStore.playersById[_extrasStore.myPlayerId];

  String? _localPhotoOf(String userId) {
    final player = userId == _communityStore.me?.id
        ? _me
        : _playersStore.playersById[_extrasStore.communityPlayers[userId]];
    final uri = player?.avatarImageUri ?? '';
    return uri.isEmpty || uri == Constants.defaultAvatartAssetsPath ? null : uri;
  }

  Uint8List? _accountPhotoOf(Player player) {
    if (player.id == _extrasStore.myPlayerId) {
      // It's sent from here
      return null;
    }

    return communityPictures[_communityStore.user(_accountIdOf(player))?.pictureId];
  }

  /// The players of shared plays have the id of their account.
  String _accountIdOf(Player player) => player.id == _extrasStore.myPlayerId
      ? _communityStore.me?.id ?? player.id
      : _extrasStore.communityPlayers.entries
              .firstWhereOrNull((entry) => entry.value == player.id)
              ?.key ??
          player.id;

  void _setStatus(PhotoStatus status) => runInAction(() => myPhotoStatus.value = status);

  /// Sends the name and the photo of the user, but only the ones that have changed.
  Future<void> shareProfile() async {
    final user = _communityStore.me;
    final player = _me;
    if (_isSharing || user == null || player == null) {
      return;
    }

    _isSharing = true;
    try {
      final file = File(await _fileService.createDocumentsFilePath(_fileName));
      var shared = await _readShared(file, user.id);
      final name = player.name?.trim() ?? '';
      if (name.isNotEmpty && name != shared.name) {
        if (name != user.name) {
          await _tolerantly(() => _communityStore.setDisplayName(name));
        }
        shared = (name: name, photo: shared.photo);
        await _writeShared(file, user.id, shared);
      }

      final photo = player.avatarFileName ?? '';
      if (!_communityStore.hasPictures) {
        _setStatus(PhotoStatus.serverOutdated);
      } else if (photo == shared.photo) {
        _setStatus(photo.isEmpty ? PhotoStatus.none : PhotoStatus.sent);
      } else if (photo != _unreadablePhoto) {
        await _sharePhoto(player, photo, (picture) async {
          await _communityStore.setPicture(picture);
          await _writeShared(file, user.id, (name: shared.name, photo: photo));
        });
      }
    } on CommunityException catch (e) {
      // Without internet for instance, there is another try the next time
      _setStatus(e.isServerOutdated ? PhotoStatus.serverOutdated : PhotoStatus.failed);
      Fimber.d('The profile was not shared: $e');
    } finally {
      _isSharing = false;
    }
  }

  Future<void> _sharePhoto(
    Player player,
    String photo,
    Future<void> Function(String? picture) send,
  ) async {
    final picture = photo.isEmpty ? null : await _pictureOf(player);
    if (picture == null && photo.isNotEmpty) {
      _unreadablePhoto = photo;
      _setStatus(PhotoStatus.unreadable);
      return;
    }

    try {
      await send(picture);
      _setStatus(photo.isEmpty ? PhotoStatus.none : PhotoStatus.sent);
    } on CommunityException catch (e) {
      if (e.code != 'invalid_picture') {
        rethrow;
      }
      _unreadablePhoto = photo;
      _setStatus(PhotoStatus.unreadable);
    }
  }

  /// There is no point in sending something again that the server doesn't want.
  Future<void> _tolerantly(Future<void> Function() action) async {
    try {
      await action();
    } on CommunityException catch (e) {
      if (e.code != 'invalid_name') {
        rethrow;
      }
    }
  }

  Future<String?> _pictureOf(Player player) async {
    final file = File(player.avatarImageUri);
    return player.avatarImageUri == Constants.defaultAvatartAssetsPath || !file.existsSync()
        ? null
        : shrink(await file.readAsBytes());
  }

  Future<({String name, String photo})> _readShared(File file, String userId) async {
    if (file.existsSync()) {
      try {
        final json = jsonDecode(await file.readAsString()) as Json;
        if (json['user'] == userId) {
          return (
            name: json['name'] as String,
            photo: json['version'] == _version ? json['photo'] as String : '',
          );
        }
      } on FormatException {
        // As if nothing had been shared
      }
    }

    return (name: '', photo: '');
  }

  Future<void> _writeShared(File file, String userId, ({String name, String photo}) shared) =>
      file.writeAsString(
        jsonEncode({
          'version': _version,
          'user': userId,
          'name': shared.name,
          'photo': shared.photo,
        }),
        flush: true,
      );

  /// The pictures are nice to have, so nobody needs to hear when it doesn't work.
  Future<void> _load() async {
    try {
      final missingIds = <String>[];
      for (final id in _communityStore.pictureIds.difference(communityPictures.keys.toSet())) {
        final file = await _cachedFile(id);
        if (file.existsSync()) {
          final bytes = await file.readAsBytes();
          runInAction(() => communityPictures[id] = bytes);
        } else {
          missingIds.add(id);
        }
      }

      for (final ids in missingIds.slices(_maxNumberOfPictures)) {
        final rows = await _client.select('pictures', {
          'id': 'in.(${ids.join(',')})',
          'select': 'id,image',
        });
        for (final row in rows) {
          final id = row['id'] as String;
          final bytes = base64Decode(row['image'] as String);
          runInAction(() => communityPictures[id] = bytes);
          final file = await _cachedFile(id);
          await file.create(recursive: true);
          await file.writeAsBytes(bytes, flush: true);
        }
      }
    } on Exception catch (e) {
      Fimber.d('The pictures were not loaded: $e');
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
