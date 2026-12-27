import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart';
import 'package:injectable/injectable.dart';
import 'package:xml/xml.dart';

import '../common/app_text.dart';
import '../models/bgg/bgg_play_record.dart';
import 'bgg_token_service.dart';

/// Has a [message] that can be shown to the user.
class BggSyncException implements Exception {
  const BggSyncException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Reads all plays and owned games of a BGG user.
@singleton
class BggSyncService {
  BggSyncService(this._tokenService);

  static const String _host = 'boardgamegeek.com';
  static const int _playsPerPage = 100;
  static const int _maxNumberOfAttempts = 6;
  static const Duration _timeout = Duration(seconds: 30);

  final BggTokenService _tokenService;

  @visibleForTesting
  Client client = Client();

  /// BGG asks to keep the number of requests low.
  @visibleForTesting
  Duration delayBetweenRequests = const Duration(seconds: 2);

  Future<List<BggPlayRecord>> fetchPlays(
    String username, {
    void Function(int fetched, int total)? onProgress,
  }) async {
    final plays = <int, BggPlayRecord>{};
    var page = 1;
    int total;
    do {
      if (page > 1) {
        await Future<void>.delayed(delayBetweenRequests);
      }

      final document = await _get('xmlapi2/plays', {'username': username, 'page': '$page'});
      final root = document.rootElement;
      if (root.name.local != 'plays') {
        throw const BggSyncException(AppText.bggSyncUserNotFound);
      }

      total = int.tryParse(root.getAttribute('total') ?? '') ?? 0;
      for (final play in parseBggPlays(root)) {
        plays[play.id] = play;
      }
      onProgress?.call(plays.length, total);
      page++;
    } while ((page - 1) * _playsPerPage < total);

    return plays.values.toList();
  }

  Future<Set<String>> fetchOwnedGameIds(String username) async {
    final document = await _get('xmlapi2/collection', {'username': username, 'own': '1'});
    if (document.rootElement.name.local != 'items') {
      throw const BggSyncException(AppText.bggSyncUserNotFound);
    }

    return document.rootElement
        .findElements('item')
        .map((item) => item.getAttribute('objectid'))
        .nonNulls
        .toSet();
  }

  Future<XmlDocument> _get(String path, Map<String, String> queryParameters) async {
    if (!_tokenService.hasToken) {
      throw const BggSyncException(AppText.bggSyncTokenMissing);
    }

    for (var attempt = 1; attempt <= _maxNumberOfAttempts; attempt++) {
      final Response response;
      try {
        response = await client
            .get(Uri.https(_host, path, queryParameters), headers: _tokenService.headers)
            .timeout(_timeout);
      } on SocketException {
        throw const BggSyncException(AppText.bggSyncNoConnection);
      } on ClientException {
        throw const BggSyncException(AppText.bggSyncNoConnection);
      } on TimeoutException {
        throw const BggSyncException(AppText.bggSyncNoConnection);
      }

      switch (response.statusCode) {
        case HttpStatus.ok:
          try {
            return XmlDocument.parse(response.body);
          } on XmlException {
            throw const BggSyncException(AppText.bggSyncUnexpectedAnswer);
          }
        case HttpStatus.unauthorized:
        case HttpStatus.forbidden:
          throw const BggSyncException(AppText.bggSyncTokenRefused);
        // BGG prepares the answer in the background or asks to slow down
        case HttpStatus.accepted:
        case HttpStatus.tooManyRequests:
        case >= HttpStatus.internalServerError:
          await Future<void>.delayed(delayBetweenRequests * attempt);
        default:
          throw const BggSyncException(AppText.bggSyncUnexpectedAnswer);
      }
    }

    throw const BggSyncException(AppText.bggSyncBusy);
  }
}

@visibleForTesting
List<BggPlayRecord> parseBggPlays(XmlElement plays) {
  final records = <BggPlayRecord>[];
  for (final play in plays.findElements('play')) {
    final item = play.getElement('item');
    final id = int.tryParse(play.getAttribute('id') ?? '');
    final date = DateTime.tryParse(play.getAttribute('date') ?? '');
    final boardGameId = item?.getAttribute('objectid');
    if (id == null || date == null || boardGameId == null) {
      continue;
    }

    final players = <BggRecordPlayer>[];
    for (final player in play.getElement('players')?.findElements('player') ?? <XmlElement>[]) {
      final username = player.getAttribute('username')?.trim() ?? '';
      final name = player.getAttribute('name')?.trim() ?? '';
      if (username.isEmpty && name.isEmpty) {
        continue;
      }

      players.add(BggRecordPlayer(
        name: name.isEmpty ? username : name,
        username: username.isEmpty ? null : username,
        score: double.tryParse((player.getAttribute('score') ?? '').replaceAll(',', '.')),
        isWinner: player.getAttribute('win') == '1',
      ));
    }

    records.add(BggPlayRecord(
      id: id,
      boardGameId: boardGameId,
      boardGameName: item?.getAttribute('name') ?? '',
      date: DateTime(date.year, date.month, date.day, 12),
      playtimeInMinutes: int.tryParse(play.getAttribute('length') ?? '') ?? 0,
      quantity: (int.tryParse(play.getAttribute('quantity') ?? '') ?? 1).clamp(1, 50),
      players: players,
    ));
  }

  return records;
}
