import 'dart:convert';
import 'dart:io';

import 'package:injectable/injectable.dart';

import '../models/community/community_models.dart';
import '../stores/notification_center.dart';
import '../utilities/community_news.dart';
import 'community_client.dart';
import 'community_notifications.dart';
import 'community_tables.dart';
import 'file_service.dart';

/// Asks the server for news and shows them. Also runs without the rest of the app.
@singleton
class CommunityNotifier {
  CommunityNotifier(this._client, this._fileService, this._notifications, this._center);

  // Text files are left out of the backups
  static const String _fileName = 'community_news.txt';

  static const String _delaysFileName = 'community_delays.txt';

  final CommunityClient _client;
  final FileService _fileService;
  final CommunityNotifications _notifications;
  final NotificationCenter _center;

  Future<int>? _checking;

  /// Asks only once, afterwards the question is still on the page of the communities.
  Future<void> preventDelaysOnce() async {
    final file = File(await _fileService.createDocumentsFilePath(_delaysFileName));
    if (file.existsSync() || !await _notifications.areDelayed()) {
      return;
    }

    await file.writeAsString('asked', flush: true);
    await _notifications.preventDelays();
  }

  /// Returns how many news there are. Throws a [CommunityException] without an answer.
  Future<int> check() => _checking ??= _check().whenComplete(() => _checking = null);

  Future<int> _check() async {
    final userId = _client.userId;
    if (userId == null) {
      return 0;
    }

    final state = await _load(userId);
    final file = File(await _fileService.createDocumentsFilePath(_fileName));
    final result = findNews(await _read(file), state, DateTime.now());
    for (final item in result.news) {
      await _notifications.show(item);
    }
    await _center.add(result.news);
    final temporaryFile = File('${file.path}.$hashCode.tmp');
    await temporaryFile.writeAsString(jsonEncode(result.state.toJson()), flush: true);
    await temporaryFile.rename(file.path);
    return result.news.length;
  }

  Future<CommunityState?> _read(File file) async {
    if (!file.existsSync()) {
      return null;
    }

    try {
      return CommunityState.fromJson(jsonDecode(await file.readAsString()) as Json);
    } catch (_) {
      // Written by another version of the app
      return null;
    }
  }

  Future<CommunityState> _load(String userId) async {
    final since = DateTime.now().subtract(const Duration(hours: 12)).toUtc().toIso8601String();
    final [friendships, invites, tables] = await Future.wait([
      _client.select('friendships', {
        'select': 'requester_id,is_accepted,'
            'requester:profiles!friendships_requester_id_fkey(*),'
            'addressee:profiles!friendships_addressee_id_fkey(*)',
      }),
      _client.select('community_invites', {
        'user_id': 'eq.$userId',
        'select': 'community:communities(id,name),'
            'inviter:profiles!community_invites_invited_by_fkey(*)',
      }),
      _client.selectTables({'starts_at': 'gte.$since'}),
    ]);

    Map<String, String> names({required bool isAccepted, required bool? isSentByMe}) => {
          for (final row in friendships)
            if (row['is_accepted'] == isAccepted &&
                (isSentByMe == null || (row['requester_id'] == userId) == isSentByMe))
              for (final user in [
                row[row['requester_id'] == userId ? 'addressee' : 'requester'] as Json,
              ])
                user['id'] as String: CommunityUser.fromJson(user).name,
        };

    return CommunityState(
      userId: userId,
      requests: names(isAccepted: false, isSentByMe: false),
      sentRequests: names(isAccepted: false, isSentByMe: true),
      friends: names(isAccepted: true, isSentByMe: null),
      invites: {
        for (final row in invites)
          (row['community'] as Json)['id'] as String: [
            (row['community'] as Json)['name'],
            if (row['inviter'] != null) CommunityUser.fromJson(row['inviter'] as Json, id: '').name,
          ].join(', '),
      },
      tables: {
        for (final row in tables) row['id'] as String: GameTable.fromJson(row),
      },
    );
  }
}
