import 'dart:io';

import 'package:injectable/injectable.dart';
import 'package:mobx/mobx.dart';

import 'file_service.dart';

/// Keeps the token that BGG requires to read its data.
///
/// The token is stored in its own text file, because text files are left out of the backups and
/// the backups may be shared.
@singleton
class BggTokenService {
  BggTokenService(this._fileService);

  static const String _fileName = 'bgg_token.txt';

  final FileService _fileService;
  final Observable<String> _token = Observable('');

  /// Shared with the HTTP clients, always has the current token.
  final Map<String, String> headers = <String, String>{};

  String get token => _token.value;

  bool get hasToken => token.isNotEmpty;

  Future<void> load() async {
    final file = await _file();
    if (file.existsSync()) {
      _setToken((await file.readAsString()).trim());
    }
  }

  Future<void> save(String token) async {
    final trimmedToken = token.trim();
    final file = await _file();
    if (trimmedToken.isEmpty) {
      if (file.existsSync()) {
        await file.delete();
      }
    } else {
      await file.writeAsString(trimmedToken);
    }

    _setToken(trimmedToken);
  }

  void _setToken(String token) {
    runInAction(() => _token.value = token);
    if (token.isEmpty) {
      headers.remove(HttpHeaders.authorizationHeader);
    } else {
      headers[HttpHeaders.authorizationHeader] = 'Bearer $token';
    }
  }

  Future<File> _file() async => File(await _fileService.createDocumentsFilePath(_fileName));
}
