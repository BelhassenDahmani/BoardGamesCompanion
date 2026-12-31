import 'dart:convert';
import 'dart:io';

import 'package:fimber/fimber.dart';
import 'package:flutter/foundation.dart';
import 'package:injectable/injectable.dart';
import 'package:mobx/mobx.dart';

import '../models/community/community_models.dart';
import '../services/file_service.dart';
import '../utilities/community_news.dart';

/// Something that has happened, whether or not Android has shown it.
@immutable
class Notice {
  const Notice({required this.item, required this.time, this.isRead = false});

  factory Notice.fromJson(Json json) => Notice(
        item: NewsItem.fromJson(json['item'] as Json),
        time: DateTime.parse(json['time'] as String).toLocal(),
        isRead: json['isRead'] as bool,
      );

  final NewsItem item;
  final DateTime time;
  final bool isRead;

  Notice get asRead => Notice(item: item, time: time, isRead: true);

  Json toJson() => {
        'item': item.toJson(),
        'time': time.toUtc().toIso8601String(),
        'isRead': isRead,
      };
}

/// Everything behind the bell. The check in the background adds to the same file.
@singleton
class NotificationCenter {
  NotificationCenter(this._fileService);

  // Text files are left out of the backups
  static const String _fileName = 'notifications.txt';
  static const int _maxNumberOfNotices = 100;

  final FileService _fileService;
  final ObservableList<Notice> _notices = ObservableList();

  /// One change after the other, so that none gets lost.
  Future<void> _lastChange = Future.value();

  /// Newest first.
  List<Notice> get notices => _notices;

  int get numberOfUnread => _notices.where((notice) => !notice.isRead).length;

  /// Something may have been added while the app was closed.
  Future<void> load() => _change((notices) => notices);

  /// The same news only counts once.
  Future<void> add(List<NewsItem> news) async {
    if (news.isEmpty) {
      return;
    }

    await _change((notices) {
      final keys = notices.map((notice) => notice.item.key).toSet();
      final now = DateTime.now();
      return [
        for (final item in news)
          if (keys.add(item.key)) Notice(item: item, time: now),
        ...notices,
      ];
    });
  }

  /// For news that take the place of older ones, whose keys start with the same [prefix].
  Future<void> replace(String prefix, NewsItem item) => _change(
        (notices) => notices.any((notice) => notice.item.key == item.key)
            ? notices
            : [
                Notice(item: item, time: DateTime.now()),
                ...notices.where((notice) => !notice.item.key.startsWith(prefix)),
              ],
      );

  Future<void> markAllAsRead() =>
      _change((notices) => notices.map((notice) => notice.asRead).toList());

  Future<void> remove(String key) =>
      _change((notices) => notices.where((notice) => notice.item.key != key).toList());

  Future<void> clear() => _change((_) => const []);

  Future<void> _change(List<Notice> Function(List<Notice> notices) change) =>
      _lastChange = _lastChange.then((_) async {
        try {
          final file = File(await _fileService.createDocumentsFilePath(_fileName));
          final notices = await _read(file);
          final changed = change(notices);
          if (!identical(changed, notices)) {
            final temporaryFile = File('${file.path}.$hashCode.tmp');
            await temporaryFile.writeAsString(
              jsonEncode(changed.take(_maxNumberOfNotices).toList()),
              flush: true,
            );
            await temporaryFile.rename(file.path);
          }
          runInAction(() => _notices
            ..clear()
            ..addAll(changed));
        } catch (e, stack) {
          Fimber.e('Notifications', ex: e, stacktrace: stack);
        }
      });

  Future<List<Notice>> _read(File file) async {
    if (!file.existsSync()) {
      return const [];
    }

    try {
      return (jsonDecode(await file.readAsString()) as List<dynamic>)
          .map((notice) => Notice.fromJson(notice as Json))
          .toList();
    } catch (_) {
      // Written by another version of the app
      return const [];
    }
  }
}
