import 'dart:io';

import '../common/app_language.dart';
import 'file_service.dart';

/// Not in the preferences, as the notifications need it too while the app is closed.
const String _fileName = 'language.txt';

Future<void> loadLanguage(FileService fileService) async {
  await initializeDates();
  final file = File(await fileService.createDocumentsFilePath(_fileName));
  if (file.existsSync()) {
    final name = (await file.readAsString()).trim();
    changeLanguage(AppLanguage.values.asNameMap()[name] ?? AppLanguage.english);
  }
}

Future<void> saveLanguage(FileService fileService, AppLanguage language) async =>
    File(await fileService.createDocumentsFilePath(_fileName))
        .writeAsString(language.name, flush: true);
