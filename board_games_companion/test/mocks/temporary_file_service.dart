import 'dart:io';

import 'package:board_games_companion/services/file_service.dart';

/// Keeps the documents in a temporary directory, there is no documents directory in tests.
class TemporaryFileService extends FileService {
  final Directory directory = Directory.systemTemp.createTempSync('bgc_test');

  @override
  Future<String> createDocumentsFilePath(String fileName, {String? filePath}) async =>
      '${directory.path}/$fileName';

  @override
  Future<String> createCacheFilePath(String fileName) async => '${directory.path}/$fileName';
}
