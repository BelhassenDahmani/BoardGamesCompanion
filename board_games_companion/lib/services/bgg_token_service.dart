import 'dart:io';

import 'package:injectable/injectable.dart';
import 'package:mobx/mobx.dart';

import 'file_service.dart';

/// Keeps the token that BGG requires to read its data.
///
/// It's the one of the user, or else the one that a community shares with its members. Both are
/// stored in text files, because these are left out of the backups and the backups may be shared.
@singleton
class BggTokenService {
  BggTokenService(this._fileService);

  static const String _fileName = 'bgg_token.txt';
  static const String _sharedFileName = 'bgg_shared_token.txt';

  final FileService _fileService;
  final Observable<String> _ownToken = Observable('');
  final Observable<String> _sharedToken = Observable('');

  /// Shared with the HTTP clients, always has the current token.
  final Map<String, String> headers = <String, String>{};

  String get ownToken => _ownToken.value;
  String get token => ownToken.isEmpty ? _sharedToken.value : ownToken;

  bool get hasOwnToken => ownToken.isNotEmpty;
  bool get hasToken => token.isNotEmpty;

  Future<void> load() async => _setTokens(
        own: await _read(_fileName),
        shared: await _read(_sharedFileName),
      );

  Future<void> save(String token) async {
    await _write(_fileName, token.trim());
    _setTokens(own: token.trim());
  }

  /// What comes from a community. An empty one when there is none anymore.
  Future<void> saveShared(String token) async {
    if (token != _sharedToken.value) {
      await _write(_sharedFileName, token);
      _setTokens(shared: token);
    }
  }

  void _setTokens({String? own, String? shared}) {
    runInAction(() {
      _ownToken.value = own ?? _ownToken.value;
      _sharedToken.value = shared ?? _sharedToken.value;
    });
    if (token.isEmpty) {
      headers.remove(HttpHeaders.authorizationHeader);
    } else {
      headers[HttpHeaders.authorizationHeader] = 'Bearer $token';
    }
  }

  Future<String> _read(String fileName) async {
    final file = await _file(fileName);
    return file.existsSync() ? (await file.readAsString()).trim() : '';
  }

  Future<void> _write(String fileName, String token) async {
    final file = await _file(fileName);
    if (token.isNotEmpty) {
      await file.writeAsString(token, flush: true);
    } else if (file.existsSync()) {
      await file.delete();
    }
  }

  Future<File> _file(String fileName) async =>
      File(await _fileService.createDocumentsFilePath(fileName));
}
