import 'dart:convert';
import 'dart:io';

import 'package:fimber/fimber.dart';
import 'package:injectable/injectable.dart';
import 'package:mobx/mobx.dart';

import '../models/bgg/bgg_play_record.dart';
import '../models/hive/board_game_details.dart';
import '../services/file_service.dart';

/// Keeps what the original app has no place for: which player is the user, who started a play,
/// which expansions were used in it, and the plays that friends logged on BGG without the user.
///
/// The plays of friends are kept apart on purpose, they never count towards the user's history.
@singleton
class PlayerExtrasStore {
  PlayerExtrasStore(this._fileService);

  static const String _fileName = 'player_extras.json';

  /// Marks an expansion that the user wants to keep apart from any base game.
  static const String noBaseGameId = '';

  final FileService _fileService;
  final Observable<String?> _myPlayerId = Observable(null);
  final ObservableMap<String, String> _firstPlayerIds = ObservableMap.of({});
  final ObservableMap<String, List<String>> _expansionIds = ObservableMap.of({});
  final ObservableMap<String, String> _baseGameIds = ObservableMap.of({});
  final ObservableMap<String, String> _movedFrom = ObservableMap.of({});
  final ObservableMap<String, List<BggPlayRecord>> _elsewherePlays = ObservableMap.of({});

  String? get myPlayerId => _myPlayerId.value;

  /// Ids of the players who started, by the id of the playthrough.
  Map<String, String> get firstPlayerIds => _firstPlayerIds;

  /// Ids of the expansions used in a play, by the id of the playthrough.
  Map<String, List<String>> get expansionIds => _expansionIds;

  /// Names of the expansions used in a play.
  List<String> expansionNames(String playthroughId, Map<String, BoardGameDetails> boardGamesById) =>
      (_expansionIds[playthroughId] ?? const [])
          .map((id) => boardGamesById[id]?.name)
          .nonNulls
          .toList();

  /// Base games picked by the user, by the id of the expansion.
  Map<String, String> get baseGameIds => _baseGameIds;

  /// Ids of the expansions that plays were moved from, by the id of the playthrough.
  Map<String, String> get movedFrom => _movedFrom;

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
      final expansionIds = (json['expansionIds'] as Map<String, dynamic>? ?? {}).map(
        (playthroughId, ids) => MapEntry(playthroughId, (ids as List<dynamic>).cast<String>()),
      );
      final baseGameIds =
          (json['baseGameIds'] as Map<String, dynamic>? ?? {}).cast<String, String>();
      final movedFrom = (json['movedFrom'] as Map<String, dynamic>? ?? {}).cast<String, String>();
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
        _expansionIds
          ..clear()
          ..addAll(expansionIds);
        _baseGameIds
          ..clear()
          ..addAll(baseGameIds);
        _movedFrom
          ..clear()
          ..addAll(movedFrom);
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

  Future<void> setExpansionIds(String playthroughId, List<String> expansionIds) async {
    runInAction(() {
      if (expansionIds.isEmpty) {
        _expansionIds.remove(playthroughId);
      } else {
        _expansionIds[playthroughId] = expansionIds;
      }
    });
    await _save();
  }

  Future<void> setBaseGameId(String expansionId, String baseGameId) async {
    runInAction(() => _baseGameIds[expansionId] = baseGameId);
    await _save();
  }

  Future<void> setMovedFrom(String playthroughId, String? expansionId) async {
    runInAction(() {
      if (expansionId == null) {
        _movedFrom.remove(playthroughId);
      } else {
        _movedFrom[playthroughId] = expansionId;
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
        'expansionIds': Map<String, List<String>>.of(_expansionIds),
        'baseGameIds': Map<String, String>.of(_baseGameIds),
        'movedFrom': Map<String, String>.of(_movedFrom),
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
