import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart';
import 'package:injectable/injectable.dart';
import 'package:mobx/mobx.dart';

import '../common/app_text.dart';
import '../models/community/community_media.dart';
import '../models/community/community_models.dart';
import '../services/community_client.dart';
import '../services/file_service.dart';
import '../utilities/photo_cleaner.dart';
import '../utilities/video_link.dart';
import 'community_store.dart';
import 'player_extras_store.dart';

/// The photos and the guides of the communities, and the guides that the user keeps to themselves.
@singleton
class CommunityMediaStore {
  CommunityMediaStore(
    this._client,
    this._communityStore,
    this._extrasStore,
    this._fileService,
  ) {
    _communityStore.onSignedOut.add(() {
      unawaited(_forgetFiles());
      runInAction(() {
        _photos.clear();
        _guides.clear();
        _usedSize.value = null;
      });
    });
  }

  /// What the server accepts, see supabase/schema.sql.
  static const int maxPhotoSize = 2 * 1024 * 1024;
  static const int totalSize = 950000000;

  static const String _cacheDirectory = 'community_photos';
  static const String _user = 'user:profiles(username)';

  final CommunityClient _client;
  final CommunityStore _communityStore;
  final PlayerExtrasStore _extrasStore;
  final FileService _fileService;

  final ObservableMap<String, List<CommunityPhoto>> _photos = ObservableMap();
  final ObservableMap<String, List<GameGuide>> _guides = ObservableMap();
  final Observable<int?> _usedSize = Observable(null);
  final Map<String, Future<File>> _downloads = {};

  @visibleForTesting
  Client webClient = Client();

  // ------------------------------------------------------------------ photos

  /// Null until they are loaded.
  List<CommunityPhoto>? photosOf(String communityId) => _photos[communityId];

  /// How many bytes the photos of all communities take on the server.
  int? get usedSize => _usedSize.value;

  Future<void> loadPhotos(String communityId) async {
    final rows = await _client.selectAll('photos', {
      'community_id': 'eq.$communityId',
      'order': 'taken_at.desc,id',
      'select': 'id,community_id,user_id,game_id,game_name,caption,taken_at,player_ids,$_user',
    });
    final usedSize = await _client.call('photos_size') as int?;
    runInAction(() {
      _photos[communityId] = rows.map((row) => CommunityPhoto.fromJson(row)).toList();
      _usedSize.value = usedSize;
    });
  }

  Future<void> addPhoto({
    required String communityId,
    required Uint8List bytes,
    required String? gameId,
    required String gameName,
    required String caption,
    required DateTime takenAt,
    required Set<String> playerIds,
  }) async {
    final contentType = photoContentType(bytes);
    final photo = withoutMetadata(bytes);
    if (contentType == null || photo.length > maxPhotoSize) {
      throw const CommunityException(AppText.photosErrorFile);
    }

    final id = await _client.call('add_photo', {
      'p_community': communityId,
      'p_game_id': gameId,
      'p_game_name': gameName,
      'p_caption': caption,
      'p_taken_at': takenAt.toUtc().toIso8601String(),
      'p_players': playerIds.toList(),
      'p_size': photo.length,
    }) as String;
    try {
      await _client.uploadFile('photos/$communityId/$id', photo, contentType);
    } on CommunityException {
      // Without its file it would be an empty frame for everybody
      try {
        await _client.call('delete_photo', {'p_photo': id});
      } on CommunityException {
        // The upload error matters more
      }
      rethrow;
    }
  }

  Future<void> deletePhoto(CommunityPhoto photo) async {
    await _deleteFile(photo.path);
    await _client.call('delete_photo', {'p_photo': photo.id});
    final file = await _cachedFile(photo);
    if (file.existsSync()) {
      await file.delete();
    }
    await loadPhotos(photo.communityId);
  }

  /// The server doesn't delete the files together with a community or an account.
  Future<void> deleteFilesOfCommunity(String communityId) =>
      _deleteFiles({'community_id': 'eq.$communityId'});

  Future<void> deleteMyFiles() => _deleteFiles({'user_id': 'eq.${_client.userId}'});

  Future<void> _deleteFiles(Map<String, String> query) async {
    try {
      final rows = await _client.selectAll('photos', {
        ...query,
        'order': 'id',
        'select': 'id,community_id',
      });
      for (final row in rows) {
        await _deleteFile('photos/${row['community_id']}/${row['id']}');
      }
    } on CommunityException catch (e) {
      if (!e.isServerOutdated) {
        rethrow;
      }
    }
  }

  Future<void> _deleteFile(String path) async {
    try {
      await _client.deleteFile(path);
    } on CommunityException catch (e) {
      // Already gone
      if (e.code != 'not_found' && e.code != '404') {
        rethrow;
      }
    }
  }

  /// Downloads the photo only once, as the free server has a monthly limit.
  Future<File> fileOf(CommunityPhoto photo) =>
      _downloads[photo.id] ??= _download(photo).whenComplete(() {
        // Must not be returned, it would wait for itself
        unawaited(_downloads.remove(photo.id));
      });

  Future<File> _download(CommunityPhoto photo) async {
    final file = await _cachedFile(photo);
    if (!file.existsSync()) {
      final bytes = await _client.downloadFile(photo.path);
      await file.create(recursive: true);
      final temporaryFile = File('${file.path}.tmp');
      await temporaryFile.writeAsBytes(bytes, flush: true);
      await temporaryFile.rename(file.path);
    }

    return file;
  }

  Future<File> _cachedFile(CommunityPhoto photo) async =>
      File(await _fileService.createCacheFilePath('$_cacheDirectory/${photo.id}'));

  Future<void> _forgetFiles() async {
    final directory = Directory(await _fileService.createCacheFilePath(_cacheDirectory));
    if (directory.existsSync()) {
      await directory.delete(recursive: true);
    }
  }

  // ------------------------------------------------------------------ guides

  /// Null until they are loaded.
  List<GameGuide>? guidesOf(String communityId) => _guides[communityId];

  /// The guides for a game: those of the user and those of their communities.
  List<GameGuide> guidesFor(String gameId, String gameName) => [
        ..._extrasStore.guides,
        for (final community in _communityStore.communities) ...?_guides[community.id],
      ].where((guide) => guide.isFor(gameId, gameName)).toList();

  Future<void> loadGuides(String communityId) async {
    final rows = await _client.selectAll('guides', {
      'community_id': 'eq.$communityId',
      'order': 'created_at.desc,id',
      'select': '*,$_user',
    });
    runInAction(
      () => _guides[communityId] = rows.map((row) => GameGuide.fromJson(row)).toList(),
    );
  }

  Future<void> loadAllGuides() async {
    if (_communityStore.isSignedIn && !_communityStore.isLoaded) {
      await _communityStore.refresh();
    }
    for (final community in _communityStore.communities.toList()) {
      await loadGuides(community.id);
    }
  }

  /// Without a [communityId] the guide stays on this phone.
  Future<void> addGuide({
    required String? communityId,
    required String? gameId,
    required String gameName,
    required VideoLink link,
    required String title,
    required String language,
  }) async {
    if (communityId == null) {
      final now = DateTime.now();
      await _extrasStore.addGuide(GameGuide(
        id: '${now.microsecondsSinceEpoch}',
        gameId: gameId,
        gameName: gameName,
        url: link.url,
        title: title,
        language: language,
        createdAt: now,
      ));
      return;
    }

    await _client.call('add_guide', {
      'p_community': communityId,
      'p_game_id': gameId,
      'p_game_name': gameName,
      'p_url': link.url,
      'p_title': title,
      'p_language': language,
    });
    await loadGuides(communityId);
  }

  Future<void> deleteGuide(GameGuide guide) async {
    final communityId = guide.communityId;
    if (communityId == null) {
      await _extrasStore.removeGuide(guide.id);
      return;
    }

    await _client.call('delete_guide', {'p_guide': guide.id});
    await loadGuides(communityId);
  }

  /// The title of a video on YouTube, null when it can't be found.
  Future<String?> titleOf(VideoLink link) async {
    if (link.youTubeId == null) {
      return null;
    }

    try {
      final response = await webClient
          .get(Uri.https('www.youtube.com', '/oembed', {'url': link.url, 'format': 'json'}))
          .timeout(const Duration(seconds: 8));
      return response.statusCode == HttpStatus.ok
          ? (jsonDecode(utf8.decode(response.bodyBytes)) as Json)['title'] as String?
          : null;
    } catch (_) {
      // The user can type it
      return null;
    }
  }
}
