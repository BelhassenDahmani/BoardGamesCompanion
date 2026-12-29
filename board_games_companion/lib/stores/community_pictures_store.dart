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
import 'players_store.dart';

/// The photos of the users and the logos of the communities that were loaded so far, by their id.
final ObservableMap<String, Uint8List> communityPictures = ObservableMap();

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

  bool _isSharing = false;

  @visibleForTesting
  Future<String?> Function(Uint8List bytes) shrink = shrinkPicture;

  Player? get _me => _playersStore.playersById[_extrasStore.myPlayerId];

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
      if (photo != shared.photo) {
        final picture = photo.isEmpty ? null : await _pictureOf(player);
        await _tolerantly(() => _communityStore.setPicture(picture));
        await _writeShared(file, user.id, (name: shared.name, photo: photo));
      }
    } on CommunityException catch (e) {
      // Without internet for instance, there is another try the next time
      Fimber.d('The profile was not shared: $e');
    } finally {
      _isSharing = false;
    }
  }

  /// There is no point in sending something again that the server doesn't want.
  Future<void> _tolerantly(Future<void> Function() action) async {
    try {
      await action();
    } on CommunityException catch (e) {
      if (e.code != 'invalid_name' && e.code != 'invalid_picture') {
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
          return (name: json['name'] as String, photo: json['photo'] as String);
        }
      } on FormatException {
        // As if nothing had been shared
      }
    }

    return (name: '', photo: '');
  }

  Future<void> _writeShared(File file, String userId, ({String name, String photo}) shared) =>
      file.writeAsString(
        jsonEncode({'user': userId, 'name': shared.name, 'photo': shared.photo}),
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
