import 'dart:convert';
import 'dart:io';

import 'package:fimber/fimber.dart';
import 'package:injectable/injectable.dart';
import 'package:mobx/mobx.dart';

import '../models/bgg/bgg_play_record.dart';
import '../services/file_service.dart';

/// Keeps what the original app has no place for: which player is the user, who started a play, and
/// the plays that friends logged on BGG without the user.
///
/// Those plays are kept apart on purpose, they never count towards the user's own history.
@singleton
class PlayerExtrasStore {
  PlayerExtrasStore(this._fileService);

  static const String _fileName = 'player_extras.json';

  final FileService _fileService;
  final Observable<String?> _myPlayerId = Observable(null);
  final ObservableMap<String, String> _firstPlayerIds = ObservableMap.of({});
  final ObservableMap<String, List<BggPlayRecord>> _elsewherePlays = ObservableMap.of({});

  String? get myPlayerId => _myPlayerId.value;

  /// Ids of the players who started, by the id of the playthrough.
  Map<String, String> get firstPlayerIds => _firstPlayerIds;

  List<BggPlayRecord> elsewherePlays(String playerId) => _elsewherePlays[playerId] ?? const [];

  Future<void> load() async {
    final file = await _file();
    if (!file.existsSync()) {
      return;
    }

    try {
      final json = jsonDecode(await file.readAsString()) as Map<String, dynamic>;
      final firstPlayerIds =
          (json['firstPlayerIds'] as Map<String, dynamic>? ?? {}).cast<String, String>();
      final elsewherePlays = (json['elsewherePlays'] as Map<String, dynamic>? ?? {}).map(
        (playerId, plays) => MapEntry(
          playerId,
          (plays as List<dynamic>)
              .map((play) => BggPlayRecord.fromJson(play as Map<String, dynamic>))
              .toList(),
        ),
      );
      runInAction(() {
        _myPlayerId.value = json['myPlayerId'] as String?;
        _firstPlayerIds
          ..clear()
          ..addAll(firstPlayerIds);
        _elsewherePlays
          ..clear()
          ..addAll(elsewherePlays);
      });
    } catch (e, stack) {
      Fimber.e('Failed to read $_fileName', ex: e, stacktrace: stack);
      // Keep the unreadable file, the next save would overwrite it
      await file.rename('${file.path}.broken');
    }
  }

  Future<void> setMyPlayerId(String? playerId) async {
    runInAction(() => _myPlayerId.value = playerId);
    await _save();
  }

  Future<void> setFirstPlayerId(String playthroughId, String? playerId) async {
    runInAction(() {
      if (playerId == null) {
        _firstPlayerIds.remove(playthroughId);
      } else {
        _firstPlayerIds[playthroughId] = playerId;
      }
    });
    await _save();
  }

  Future<void> setElsewherePlays(String playerId, List<BggPlayRecord> plays) async {
    runInAction(() => _elsewherePlays[playerId] = plays);
    await _save();
  }

  Future<void> _save() async {
    final file = await _file();
    final temporaryFile = File('${file.path}.tmp');
    await temporaryFile.writeAsString(
      jsonEncode(<String, dynamic>{
        'myPlayerId': myPlayerId,
        'firstPlayerIds': Map<String, String>.of(_firstPlayerIds),
        'elsewherePlays': <String, dynamic>{
          for (final entry in _elsewherePlays.entries)
            entry.key: entry.value.map((play) => play.toJson()).toList(),
        },
      }),
      flush: true,
    );
    await temporaryFile.rename(file.path);
  }

  Future<File> _file() async => File(await _fileService.createDocumentsFilePath(_fileName));
}
