import 'dart:convert';
import 'dart:io';

import 'package:fimber/fimber.dart';
import 'package:injectable/injectable.dart';
import 'package:mobx/mobx.dart';

import '../models/bgg/bgg_play_record.dart';
import '../models/community/community_media.dart';
import '../models/hive/board_game_details.dart';
import '../models/play_pause.dart';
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

  final ObservableMap<String, String> _communityPlayers = ObservableMap.of({});
  final ObservableList<GameGuide> _guides = ObservableList();
  final ObservableMap<String, List<String>> _gameOwners = ObservableMap.of({});
  final ObservableMap<String, String> _ownerNames = ObservableMap.of({});
  final ObservableMap<String, List<String>> _refusedOwners = ObservableMap.of({});

  final ObservableMap<String, List<String>> _hiddenSetups = ObservableMap.of({});
  final ObservableMap<String, String> _replacedGames = ObservableMap.of({});
  final ObservableMap<String, String> _importedPlays = ObservableMap.of({});
  final Map<String, String> _importedVersions = {};
  final ObservableMap<String, PlayPause> _playPauses = ObservableMap.of({});

  String? get myPlayerId => _myPlayerId.value;

  /// Ids of the players who started, by the id of the playthrough.
  Map<String, String> get firstPlayerIds => _firstPlayerIds;

  /// Members that the user doesn't want to link for now, by the id of the community.
  Map<String, List<String>> get hiddenSetups => _hiddenSetups;

  /// Ids of the editions that took over the history of a game, by the id of that game.
  Map<String, String> get replacedGames => _replacedGames;

  /// Ids of the shared plays that were copied to this phone, by the id of the copy.
  Map<String, String> get importedPlays => _importedPlays;

  /// What the shared play was like when it was last copied, by the id of the copy.
  Map<String, String> get importedVersions => _importedVersions;

  /// The pauses of the running plays, by the id of the playthrough.
  Map<String, PlayPause> get playPauses => _playPauses;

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

  /// Ids of the players who have an account, by the id of the account.
  Map<String, String> get communityPlayers => _communityPlayers;

  /// Ids of the players or accounts that own a game of friends, by the id of the game.
  Map<String, List<String>> get gameOwners => _gameOwners;

  /// Names of the owners who aren't players on this phone, by the id of their account.
  Map<String, String> get ownerNames => _ownerNames;

  /// Owners that the user has turned down, by the id of the game.
  Map<String, List<String>> get refusedOwners => _refusedOwners;

  /// Links to videos that only the user sees.
  List<GameGuide> get guides => _guides;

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
      final communityPlayers =
          (json['communityPlayers'] as Map<String, dynamic>? ?? {}).cast<String, String>();
      final guides = (json['guides'] as List<dynamic>? ?? [])
          .map((guide) => GameGuide.fromJson(guide as Map<String, dynamic>))
          .toList();
      final gameOwners = (json['gameOwners'] as Map<String, dynamic>? ?? {}).map(
        (gameId, ids) => MapEntry(gameId, (ids as List<dynamic>).cast<String>()),
      );
      final ownerNames =
          (json['ownerNames'] as Map<String, dynamic>? ?? {}).cast<String, String>();
      final refusedOwners = (json['refusedOwners'] as Map<String, dynamic>? ?? {}).map(
        (gameId, ids) => MapEntry(gameId, (ids as List<dynamic>).cast<String>()),
      );
      final playPauses = (json['playPauses'] as Map<String, dynamic>? ?? {}).map(
        (playthroughId, pause) =>
            MapEntry(playthroughId, PlayPause.fromJson(pause as Map<String, dynamic>)),
      );
      final hiddenSetups = (json['hiddenSetups'] as Map<String, dynamic>? ?? {}).map(
        (communityId, ids) => MapEntry(communityId, (ids as List<dynamic>).cast<String>()),
      );
      final replacedGames =
          (json['replacedGames'] as Map<String, dynamic>? ?? {}).cast<String, String>();
      runInAction(() {
        _importedPlays
          ..clear()
          ..addAll((json['importedPlays'] as Map<String, dynamic>? ?? {}).cast<String, String>());
        _importedVersions
          ..clear()
          ..addAll(
            (json['importedVersions'] as Map<String, dynamic>? ?? {}).cast<String, String>(),
          );
        _replacedGames
          ..clear()
          ..addAll(replacedGames);
        _hiddenSetups
          ..clear()
          ..addAll(hiddenSetups);
        _playPauses
          ..clear()
          ..addAll(playPauses);
        _gameOwners
          ..clear()
          ..addAll(gameOwners);
        _ownerNames
          ..clear()
          ..addAll(ownerNames);
        _refusedOwners
          ..clear()
          ..addAll(refusedOwners);
        _communityPlayers
          ..clear()
          ..addAll(communityPlayers);
        _guides
          ..clear()
          ..addAll(guides);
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
    runInAction(() {
      _myPlayerId.value = playerId;
      // The user can't be another member as well
      _communityPlayers.removeWhere((_, otherPlayerId) => otherPlayerId == playerId);
    });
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

  Future<void> addImportedPlays(
    Map<String, String> sharedIds,
    Map<String, String> firstPlayerIds, {
    Map<String, String> versions = const {},
    Map<String, List<String>> expansionIds = const {},
  }) async {
    runInAction(() {
      _importedPlays.addAll(sharedIds);
      _firstPlayerIds.addAll(firstPlayerIds);
      _importedVersions.addAll(versions);
      _expansionIds.addAll(expansionIds);
    });
    await _save();
  }

  Future<void> hideSetup(String communityId, List<String> memberIds) async {
    runInAction(() => _hiddenSetups[communityId] = memberIds);
    await _save();
  }

  Future<void> setPlayPause(String playthroughId, PlayPause? pause) async {
    if (pause == null && !_playPauses.containsKey(playthroughId)) {
      return;
    }

    runInAction(() {
      if (pause == null) {
        _playPauses.remove(playthroughId);
      } else {
        _playPauses[playthroughId] = pause;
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

  /// A player can only be one member.
  Future<void> setCommunityPlayer(String userId, String? playerId) async {
    runInAction(() {
      _communityPlayers.removeWhere((_, otherPlayerId) => otherPlayerId == playerId);
      if (playerId == null) {
        _communityPlayers.remove(userId);
      } else {
        _communityPlayers[userId] = playerId;
      }
    });
    await _save();
  }

  /// Changes the owners of several games at once. [names] are the ones of owners who aren't players.
  Future<void> setGameOwners(
    Map<String, List<String>> ownerIds, {
    Map<String, String> names = const {},
  }) async {
    runInAction(() {
      for (final entry in ownerIds.entries) {
        if (entry.value.isEmpty) {
          _gameOwners.remove(entry.key);
        } else {
          _gameOwners[entry.key] = entry.value;
        }
      }
      _ownerNames.addAll(names);
    });
    await _save();
  }

  Future<void> setRefusedOwners(String gameId, List<String> ownerIds) async {
    runInAction(() => _refusedOwners[gameId] = ownerIds);
    await _save();
  }

  /// The [records] from BGG, with the games that the user has replaced with another edition.
  List<BggPlayRecord> withReplacedGames(
    List<BggPlayRecord> records,
    Map<String, BoardGameDetails> boardGamesById,
  ) =>
      records.map((record) {
        final game = boardGamesById[_replacedGames[record.boardGameId]];
        return game == null ? record : record.withGame(game.id, game.name);
      }).toList();

  /// Everything noted about a game now belongs to [newGame], and so do the [expansionIds].
  Future<void> replaceGame(
    String gameId,
    BoardGameDetails newGame, {
    Iterable<String> expansionIds = const [],
  }) async {
    void merge(ObservableMap<String, List<String>> idsByGameId) {
      final ids = idsByGameId.remove(gameId);
      if (ids != null) {
        idsByGameId[newGame.id] = {...?idsByGameId[newGame.id], ...ids}.toList();
      }
    }

    runInAction(() {
      merge(_gameOwners);
      merge(_refusedOwners);
      for (final expansionId in [
        ...expansionIds,
        for (final entry in _baseGameIds.entries)
          if (entry.value == gameId) entry.key,
      ]) {
        _baseGameIds[expansionId] = newGame.id;
      }
      for (final (index, guide) in _guides.toList().indexed) {
        if (guide.gameId == gameId) {
          _guides[index] = guide.withGame(newGame.id, newGame.name);
        }
      }
      for (final playerId in _elsewherePlays.keys.toList()) {
        _elsewherePlays[playerId] = [
          for (final play in _elsewherePlays[playerId]!)
            play.boardGameId == gameId ? play.withGame(newGame.id, newGame.name) : play,
        ];
      }

      // It may be the way back, or not the first time
      _replacedGames.remove(newGame.id);
      for (final id in _replacedGames.keys.toList()) {
        if (_replacedGames[id] == gameId) {
          _replacedGames[id] = newGame.id;
        }
      }
      _replacedGames[gameId] = newGame.id;
    });
    await _save();
  }

  Future<void> addGuide(GameGuide guide) async {
    runInAction(() => _guides.insert(0, guide));
    await _save();
  }

  Future<void> removeGuide(String id) async {
    runInAction(() => _guides.removeWhere((guide) => guide.id == id));
    await _save();
  }

  Future<void> _save() async {
    final file = await _file();
    final temporaryFile = File('${file.path}.tmp');
    await temporaryFile.writeAsString(
      jsonEncode(<String, dynamic>{
        'myPlayerId': myPlayerId,
        'firstPlayerIds': Map<String, String>.of(_firstPlayerIds),
        'importedPlays': Map<String, String>.of(_importedPlays),
        'importedVersions': _importedVersions,
        'replacedGames': Map<String, String>.of(_replacedGames),
        'hiddenSetups': Map<String, List<String>>.of(_hiddenSetups),
        'playPauses': <String, dynamic>{
          for (final entry in _playPauses.entries) entry.key: entry.value.toJson(),
        },
        'expansionIds': Map<String, List<String>>.of(_expansionIds),
        'baseGameIds': Map<String, String>.of(_baseGameIds),
        'movedFrom': Map<String, String>.of(_movedFrom),
        'communityPlayers': Map<String, String>.of(_communityPlayers),
        'gameOwners': Map<String, List<String>>.of(_gameOwners),
        'ownerNames': Map<String, String>.of(_ownerNames),
        'refusedOwners': Map<String, List<String>>.of(_refusedOwners),
        'guides': _guides.map((guide) => guide.toJson()).toList(),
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
