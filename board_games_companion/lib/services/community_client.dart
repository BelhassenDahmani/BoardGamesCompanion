import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart';
import 'package:injectable/injectable.dart';

import '../common/app_text.dart';
import '../models/community/community_models.dart';
import 'file_service.dart';

/// Has a [message] that can be shown to the user.
class CommunityException implements Exception {
  const CommunityException(this.message, {this.code});

  /// The database hasn't got the function or the table yet.
  static const Set<String> _outdatedCodes = {'PGRST202', 'PGRST205', '42P01', '42883'};

  final String message;

  /// How the server calls the problem, if it has answered at all.
  final String? code;

  bool get isServerOutdated => _outdatedCodes.contains(code);

  @override
  String toString() => message;
}

/// Talks to the server of the communities and keeps the user signed in.
///
/// The address and the key are public on purpose, they only tell which project to talk to. What
/// anybody may see or do is decided by the rules in supabase/schema.sql.
@singleton
class CommunityClient {
  CommunityClient(this._fileService);

  static const Duration _timeout = Duration(seconds: 20);
  static const Duration _fileTimeout = Duration(minutes: 2);
  static const Duration _expiryMargin = Duration(minutes: 1);

  // Text files are left out of the backups, and the backups may be shared
  static const String _fileName = 'community_session.txt';

  final FileService _fileService;

  @visibleForTesting
  Client client = Client();

  /// The build for the test on an emulator talks to a made up server.
  static const String _defaultUrl = String.fromEnvironment(
    'COMMUNITY_URL',
    defaultValue: 'https://rssdiywonrxhojzgemjb.supabase.co',
  );

  @visibleForTesting
  Uri baseUri = Uri.parse(_defaultUrl);

  @visibleForTesting
  String publishableKey = 'sb_publishable_TOge197H-MiB9bQ_1IspQg_D02QKm5G';

  _Session? _session;
  Future<void>? _refreshing;

  bool get isSignedIn => _session != null;
  String? get userId => _session?.userId;

  Future<void> load() async {
    try {
      _session = await _readSession();
    } catch (_) {
      // Signing in again is all it takes
      await (await _file()).delete();
    }
  }

  Future<void> signUp(String email, String password) async {
    final json = await _auth('signup', {'email': email.trim(), 'password': password});
    if (json['access_token'] == null) {
      throw const CommunityException(AppText.communityErrorConfirmEmail);
    }
    await _setSession(_Session.fromAuth(json));
  }

  Future<void> signIn(String email, String password) async => _setSession(_Session.fromAuth(
        await _auth(
          'token',
          {'email': email.trim(), 'password': password},
          query: {'grant_type': 'password'},
        ),
      ));

  /// Sends an email with a code. The server never tells whether the account exists.
  Future<void> requestPasswordCode(String email) =>
      _auth('recover', {'email': email.trim()});

  Future<void> signInWithCode(String email, String code) async =>
      _setSession(_Session.fromAuth(
        await _auth('verify', {'type': 'recovery', 'email': email.trim(), 'token': code.trim()}),
      ));

  Future<void> signOut() async {
    try {
      await _send('POST', '/auth/v1/logout', query: {'scope': 'local'});
    } on CommunityException {
      // The phone forgets the session either way
    }
    await _setSession(null);
  }

  /// For an account that doesn't exist anymore.
  Future<void> forget() => _setSession(null);

  Future<void> changePassword(String password) =>
      _send('PUT', '/auth/v1/user', body: {'password': password});

  Future<List<Json>> select(String table, Map<String, String> query) async =>
      (await _send('GET', '/rest/v1/$table', query: query) as List<dynamic>).cast<Json>();

  /// The server cuts long lists, so this asks until there is nothing left. Needs an order.
  Future<List<Json>> selectAll(String table, Map<String, String> query) async {
    const pageSize = 1000;
    final rows = <Json>[];
    while (true) {
      final page = await select(
        table,
        {...query, 'limit': '$pageSize', 'offset': '${rows.length}'},
      );
      rows.addAll(page);
      if (page.length < pageSize) {
        return rows;
      }
    }
  }

  Future<void> uploadFile(String path, Uint8List bytes, String contentType) => _send(
        'POST',
        '/storage/v1/object/$path',
        bytes: bytes,
        contentType: contentType,
      );

  Future<Uint8List> downloadFile(String path) async {
    final response = await _sendRaw(
      'GET',
      '/storage/v1/object/authenticated/$path',
      isFile: true,
    );
    if (response.statusCode != HttpStatus.ok) {
      _read(response);
    }

    return response.bodyBytes;
  }

  Future<void> deleteFile(String path) => _send('DELETE', '/storage/v1/object/$path');

  Future<dynamic> call(String function, [Json parameters = const {}]) =>
      _send('POST', '/rest/v1/rpc/$function', body: parameters);

  Future<dynamic> _send(
    String method,
    String path, {
    Map<String, String>? query,
    Json? body,
    Uint8List? bytes,
    String? contentType,
  }) async =>
      _read(await _sendRaw(
        method,
        path,
        query: query,
        body: body,
        bytes: bytes,
        contentType: contentType,
        isFile: bytes != null,
      ));

  Future<Response> _sendRaw(
    String method,
    String path, {
    Map<String, String>? query,
    Json? body,
    Uint8List? bytes,
    String? contentType,
    bool isFile = false,
  }) async {
    await _refreshIfNeeded();
    Future<Response> send() => _request(
          method,
          path,
          query: query,
          body: body,
          bytes: bytes,
          contentType: contentType,
          timeout: isFile ? _fileTimeout : _timeout,
        );
    final response = await send();
    if (response.statusCode == HttpStatus.unauthorized && isSignedIn) {
      await _refresh();
      return send();
    }

    return response;
  }

  Future<Json> _auth(String path, Json body, {Map<String, String>? query}) async =>
      _read(await _request('POST', '/auth/v1/$path', query: query, body: body, isAnonymous: true))
          as Json;

  Future<Response> _request(
    String method,
    String path, {
    Map<String, String>? query,
    Json? body,
    Uint8List? bytes,
    String? contentType,
    Duration timeout = _timeout,
    bool isAnonymous = false,
  }) async {
    final request = Request(method, baseUri.replace(path: path, queryParameters: query))
      ..headers.addAll({
        'apikey': publishableKey,
        // The storage refuses requests that announce a body and have none
        if (body != null || bytes != null)
          HttpHeaders.contentTypeHeader: contentType ?? 'application/json',
        if (!isAnonymous && isSignedIn)
          HttpHeaders.authorizationHeader: 'Bearer ${_session!.accessToken}',
      });
    if (body != null) {
      request.body = jsonEncode(body);
    } else if (bytes != null) {
      request.bodyBytes = bytes;
    }

    try {
      return await Response.fromStream(await client.send(request).timeout(timeout))
          .timeout(timeout);
    } on TimeoutException {
      throw const CommunityException(AppText.communityErrorOffline);
    } on SocketException {
      throw const CommunityException(AppText.communityErrorOffline);
    } on ClientException {
      throw const CommunityException(AppText.communityErrorOffline);
    }
  }

  dynamic _read(Response response) {
    dynamic json;
    try {
      json = response.bodyBytes.isEmpty ? null : jsonDecode(utf8.decode(response.bodyBytes));
    } on FormatException {
      json = null;
    }
    if (response.statusCode >= 200 && response.statusCode < 300) {
      return json;
    }

    final error = json is Json ? json : const <String, dynamic>{};
    final codes = [error['error_code'], error['code'], error['error'], error['message']];
    for (final code in codes) {
      final message = AppText.communityErrors[code];
      if (message != null) {
        throw CommunityException(message, code: '$code');
      }
    }

    throw CommunityException(
      '${AppText.communityErrorUnknown} (${error['message'] ?? error['msg'] ?? response.statusCode})',
      code: '${error['code'] ?? error['error'] ?? response.statusCode}',
    );
  }

  Future<void> _refreshIfNeeded() async {
    final session = _session;
    if (session != null && session.expiresAt.isBefore(DateTime.now().add(_expiryMargin))) {
      await _refresh();
    }
  }

  /// A refresh token works only once, so all requests have to wait for the same refresh.
  Future<void> _refresh() =>
      _refreshing ??= _requestNewSession().whenComplete(() => _refreshing = null);

  ///
  /// The check for news in the background shares the session, so it might have refreshed it before.
  Future<void> _requestNewSession() async {
    if (await _adoptStoredSession()) {
      return;
    }

    final response = await _request(
      'POST',
      '/auth/v1/token',
      query: {'grant_type': 'refresh_token'},
      body: {'refresh_token': _session!.refreshToken},
      isAnonymous: true,
    );
    if (response.statusCode >= 400 && response.statusCode < 500 && response.statusCode != 429) {
      if (await _adoptStoredSession()) {
        return;
      }
      await _setSession(null);
      throw const CommunityException(AppText.communityErrorSignInAgain);
    }
    final session = _Session.fromAuth(_read(response) as Json);
    if (!(await _file()).existsSync()) {
      // Signed out in the meantime
      _session = null;
      throw const CommunityException(AppText.communityErrorSignInAgain);
    }
    await _setSession(session);
  }

  /// Returns whether another part of the app has got a newer session.
  Future<bool> _adoptStoredSession() async {
    final stored = await _readSession();
    if (stored == null ||
        stored.userId != _session?.userId ||
        stored.refreshToken == _session?.refreshToken ||
        stored.expiresAt.isBefore(DateTime.now().add(_expiryMargin))) {
      return false;
    }

    _session = stored;
    return true;
  }

  Future<_Session?> _readSession() async {
    final file = await _file();
    return file.existsSync()
        ? _Session.fromJson(jsonDecode(await file.readAsString()) as Json)
        : null;
  }

  Future<void> _setSession(_Session? session) async {
    _session = session;
    final file = await _file();
    if (session != null) {
      // Never leave half a file for the other part of the app to read
      final temporaryFile = File('${file.path}.$hashCode.tmp');
      await temporaryFile.writeAsString(jsonEncode(session.toJson()), flush: true);
      await temporaryFile.rename(file.path);
    } else if (file.existsSync()) {
      await file.delete();
    }
  }

  Future<File> _file() async => File(await _fileService.createDocumentsFilePath(_fileName));
}

class _Session {
  const _Session({
    required this.userId,
    required this.accessToken,
    required this.refreshToken,
    required this.expiresAt,
  });

  factory _Session.fromAuth(Json json) => _Session(
        userId: (json['user'] as Json)['id'] as String,
        accessToken: json['access_token'] as String,
        refreshToken: json['refresh_token'] as String,
        expiresAt: DateTime.now().add(Duration(seconds: json['expires_in'] as int)),
      );

  factory _Session.fromJson(Json json) => _Session(
        userId: json['userId'] as String,
        accessToken: json['accessToken'] as String,
        refreshToken: json['refreshToken'] as String,
        expiresAt: DateTime.parse(json['expiresAt'] as String),
      );

  final String userId;
  final String accessToken;
  final String refreshToken;
  final DateTime expiresAt;

  Json toJson() => {
        'userId': userId,
        'accessToken': accessToken,
        'refreshToken': refreshToken,
        'expiresAt': expiresAt.toIso8601String(),
      };
}
