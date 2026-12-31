import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:fimber/fimber.dart';
import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:flutter/services.dart';
import 'package:http/http.dart';
import 'package:injectable/injectable.dart';
import 'package:mobx/mobx.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:sprintf/sprintf.dart';

import '../common/app_text.dart';
import '../models/app_update.dart';
import '../stores/notification_center.dart';
import '../utilities/community_news.dart';
import 'file_service.dart';

/// Finds new versions of the app, which .github/workflows/publish.yml puts on GitHub.
///
/// Android only installs an update that was signed with the same key.
@singleton
class AppUpdates {
  AppUpdates(this._fileService, this._center);

  /// The build for the test on an emulator looks at a made up server.
  static const String _releases = String.fromEnvironment(
    'RELEASES_URL',
    defaultValue: 'https://github.com/BelhassenDahmani/BoardGamesCompanion/releases',
  );
  static final Uri _newest = Uri.parse('$_releases/latest/download/version.json');

  static const MethodChannel _channel = MethodChannel('tndice/updates');
  static const Duration _checkInterval = Duration(hours: 1);
  static const Duration _timeout = Duration(seconds: 20);
  static const Duration _downloadTimeout = Duration(seconds: 60);

  // Text files are left out of the backups
  static const String _postponedFileName = 'app_update.txt';
  static const String _notesFileName = 'patch_notes.txt';

  final FileService _fileService;
  final NotificationCenter _center;

  @visibleForTesting
  Client client = Client();

  final Observable<AppUpdate?> _available = Observable(null);
  DateTime? _checkedAt;

  /// Null when the app is up to date, or it isn't known yet.
  AppUpdate? get available => _available.value;

  /// Nobody waits for this, so it stays silent without a connection.
  Future<AppUpdate?> check() async {
    final checkedAt = _checkedAt;
    if (checkedAt != null && DateTime.now().difference(checkedAt) < _checkInterval) {
      return available;
    }

    try {
      final response = await client.get(_newest).timeout(_timeout);
      if (response.statusCode != HttpStatus.ok) {
        // Nothing has been published yet
        return available;
      }

      final update = AppUpdate.fromJson(
        jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>,
      );
      _checkedAt = DateTime.now();
      final info = await PackageInfo.fromPlatform();
      final isNewer = update.build > (int.tryParse(info.buildNumber) ?? 0) &&
          update.url.toString().startsWith('$_releases/download/');
      runInAction(() => _available.value = isNewer ? update : null);
      if (isNewer) {
        await _center.add([_newsOf(update)]);
      }
    } catch (e) {
      Fimber.d('No news about updates: $e');
    }

    return available;
  }

  /// For the check in the background. Null when there is no update, or the user has heard of it.
  Future<NewsItem?> findNews() async {
    await _center.load();
    final knownKeys = _center.notices.map((notice) => notice.item.key).toSet();
    final update = await check();
    final news = update == null ? null : _newsOf(update);
    return news == null || knownKeys.contains(news.key) ? null : news;
  }

  NewsItem _newsOf(AppUpdate update) => NewsItem(
        key: 'update-${update.build}',
        channel: NewsChannel.app,
        title: sprintf(AppText.updateTitleFormat, [update.version]),
        body: AppText.updateNoticeText,
      );

  /// Whether to ask the user about the [update] now. "Later" is enough for a day.
  Future<bool> isDue(AppUpdate update) async {
    final file = File(await _fileService.createDocumentsFilePath(_postponedFileName));
    return !file.existsSync() || await file.readAsString() != _postponedMark(update);
  }

  Future<void> postpone(AppUpdate update) async =>
      File(await _fileService.createDocumentsFilePath(_postponedFileName))
          .writeAsString(_postponedMark(update), flush: true);

  String _postponedMark(AppUpdate update) {
    final now = DateTime.now();
    return '${update.build} ${now.year}-${now.month}-${now.day}';
  }

  /// Returns the path of the file. Throws when something is wrong with it.
  Future<String> download(AppUpdate update, {void Function(double progress)? onProgress}) async {
    final directory = Directory(await _fileService.createCacheFilePath('updates'));
    final file = File('${directory.path}/TN-Dice-Companion-${update.build}.apk');
    if (file.existsSync() && await _isComplete(file, update)) {
      return file.path;
    }

    // Older ones aren't needed any more
    if (directory.existsSync()) {
      await directory.delete(recursive: true);
    }
    await directory.create(recursive: true);
    final response = await client.send(Request('GET', update.url)).timeout(_timeout);
    if (response.statusCode != HttpStatus.ok) {
      throw HttpException('${response.statusCode}', uri: update.url);
    }

    final sink = file.openWrite();
    try {
      var received = 0;
      await for (final bytes in response.stream.timeout(_downloadTimeout)) {
        sink.add(bytes);
        received += bytes.length;
        onProgress?.call(update.size == 0 ? 0 : (received / update.size).clamp(0, 1).toDouble());
      }
    } finally {
      await sink.close();
    }
    if (!await _isComplete(file, update)) {
      await file.delete();
      throw const FormatException('Another file than expected');
    }

    return file.path;
  }

  Future<bool> _isComplete(File file, AppUpdate update) async =>
      (await sha256.bind(file.openRead()).first).toString() == update.sha256;

  /// The app closes when everything goes well. Android may ask the user before that, and
  /// [onFailed] tells whether it was them who has cancelled.
  Future<void> install(String path, {void Function({required bool isCancelled})? onFailed}) {
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'failed') {
        onFailed?.call(isCancelled: call.arguments == true);
      }
    });
    return _channel.invokeMethod('install', path);
  }

  /// The way of a downloaded file, in case the phone doesn't accept the other one.
  Future<void> open(String path) => _channel.invokeMethod('open', path);

  // ------------------------------------------------------------------ patch notes

  /// All versions, newest first.
  Future<List<PatchNotes>> loadPatchNotes() async =>
      (jsonDecode(await rootBundle.loadString('assets/patch_notes.json')) as List<dynamic>)
          .map((notes) => PatchNotes.fromJson(notes as Map<String, dynamic>))
          .toList();

  /// What has changed since the user has last opened the app. Empty after the first installation,
  /// and once [markPatchNotesAsSeen] was called.
  Future<List<PatchNotes>> findUnseenPatchNotes() async {
    final info = await PackageInfo.fromPlatform();
    final file = File(await _fileService.createDocumentsFilePath(_notesFileName));
    final seenVersion = file.existsSync() ? await file.readAsString() : null;
    if (seenVersion == info.version) {
      return const [];
    }

    // Versions before 1.6 haven't left a file
    final isNew = seenVersion == null &&
        (info.installTime == null || info.installTime == info.updateTime);
    if (isNew) {
      await markPatchNotesAsSeen();
      return const [];
    }

    return (await loadPatchNotes())
        .takeWhile((notes) => notes.version != seenVersion)
        .toList();
  }

  Future<void> markPatchNotesAsSeen() async =>
      File(await _fileService.createDocumentsFilePath(_notesFileName))
          .writeAsString((await PackageInfo.fromPlatform()).version, flush: true);
}
