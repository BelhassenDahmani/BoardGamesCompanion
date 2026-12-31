import 'dart:convert';

import 'package:collection/collection.dart';
import 'package:flutter/foundation.dart';

import '../extensions/string_extensions.dart';
import '../models/hive/board_game_details.dart';
import '../models/hive/player.dart';
import '../models/hive/playthrough.dart';
import '../models/hive/score.dart';
import 'bg_stats_exporter.dart';

/// A game or a player in Board Game Stats.
@immutable
class BgStatsEntry {
  const BgStatsEntry(this.json);

  final Map<String, dynamic> json;

  int get id => (json['id'] as num).toInt();
  String get uuid => json['uuid'] as String;
  String get name => '${json['name'] ?? ''}'.trim();
  String get bggUsername => '${json['bggUsername'] ?? ''}'.trim();
  int get bggId => int.tryParse('${json['bggId']}') ?? 0;
}

@immutable
class BgStatsPlay {
  const BgStatsPlay({
    required this.uuid,
    required this.gameId,
    required this.date,
    required this.pointsByPlayer,
  });

  final String uuid;
  final int gameId;
  final DateTime date;

  /// Null for players without points.
  final Map<int, double?> pointsByPlayer;
}

/// What the file has inside that Board Game Stats makes under "Export, import and backup".
class BgStatsBackup {
  const BgStatsBackup({
    required this.players,
    required this.games,
    required this.plays,
    this.myId,
  });

  /// Throws a [FormatException] when it's another file.
  factory BgStatsBackup.parse(String text) {
    final json = jsonDecode(text.startsWith('\uFEFF') ? text.substring(1) : text);
    if (json is! Map<String, dynamic> || json['players'] is! List || json['plays'] is! List) {
      throw const FormatException('This is not a backup of BG Stats');
    }

    Iterable<Map<String, dynamic>> listOf(String key) =>
        (json[key] as List? ?? const <dynamic>[]).whereType<Map<String, dynamic>>();
    List<BgStatsEntry> entriesOf(String key) => [
          for (final entry in listOf(key))
            if (entry['id'] is num && entry['uuid'] is String) BgStatsEntry(entry),
        ];
    final userInfo = json['userInfo'];
    return BgStatsBackup(
      players: entriesOf('players'),
      games: entriesOf('games'),
      plays: [
        for (final play in listOf('plays'))
          if ((play['gameRefId'], DateTime.tryParse('${play['playDate']}'))
              case (final num gameId, final DateTime date))
            BgStatsPlay(
              uuid: '${play['uuid'] ?? ''}',
              gameId: gameId.toInt(),
              date: date,
              pointsByPlayer: {
                for (final score in play['playerScores'] as List? ?? const <dynamic>[])
                  if (score is Map<String, dynamic> && score['playerRefId'] is num)
                    (score['playerRefId'] as num).toInt(): double.tryParse('${score['score']}'),
              },
            ),
      ],
      myId: userInfo is Map<String, dynamic> && userInfo['meRefId'] is num
          ? (userInfo['meRefId'] as num).toInt()
          : null,
    );
  }

  final List<BgStatsEntry> players;
  final List<BgStatsEntry> games;
  final List<BgStatsPlay> plays;

  /// The player who is the owner of the phone.
  final int? myId;
}

/// Finds out which games, players and plays Board Game Stats has already.
///
/// Board Game Stats itself only recognises what has the same uuid, so without this everything
/// that was noted in both apps would be there twice.
class BgStatsMatching extends ChangeNotifier {
  BgStatsMatching({
    required this.backup,
    required this.playersById,
    required this.boardGamesById,
    required Iterable<Playthrough> playthroughs,
    required Iterable<Score> scores,
    this.myPlayerId,
    Map<String, String?> pickedPlayers = const {},
    Map<String, String?> pickedGames = const {},
  })  : playthroughs = [
          for (final playthrough in playthroughs)
            if (boardGamesById.containsKey(playthrough.boardGameId)) playthrough,
        ].sortedBy((playthrough) => playthrough.startDate),
        _pickedPlayers = Map.of(pickedPlayers),
        _pickedGames = Map.of(pickedGames) {
    for (final score in scores) {
      if (score.playthroughId != null) {
        (_points[score.playthroughId!] ??= {})[score.playerId] = score.score;
      }
    }
    _match();
  }

  final BgStatsBackup backup;
  final Map<String, Player> playersById;
  final Map<String, BoardGameDetails> boardGamesById;
  final List<Playthrough> playthroughs;
  final String? myPlayerId;

  final Map<String, Map<String, double?>> _points = {};

  /// Chosen by the user, with the uuid of Board Game Stats, or null for a new one.
  final Map<String, String?> _pickedPlayers;
  final Map<String, String?> _pickedGames;
  final Set<String> _sentAnyway = {};

  Map<String, BgStatsEntry> _players = {};
  Map<String, BgStatsEntry> _games = {};
  Set<String> _guessedPlayers = {};
  Map<String, BgStatsPlay> _existingPlays = {};

  Map<String, String?> get pickedPlayers => _pickedPlayers;
  Map<String, String?> get pickedGames => _pickedGames;

  /// The players of Board Game Stats by the ids of the players in this app.
  Map<String, BgStatsEntry> get players => _players;
  Map<String, BgStatsEntry> get games => _games;

  /// Only the points in the plays say who they are, so the user has to check them.
  Set<String> get guessedPlayers => _guessedPlayers;

  /// The plays that both apps have, by the ids of this app.
  Map<String, BgStatsPlay> get existingPlays => _existingPlays;

  late final Set<String> playerIds = {
    for (final playthrough in playthroughs) ...playthrough.playerIds,
  };
  late final Set<String> gameIds = {
    for (final playthrough in playthroughs) playthrough.boardGameId,
  };

  bool isLeftOut(String playthroughId) =>
      _existingPlays.containsKey(playthroughId) && !_sentAnyway.contains(playthroughId);

  void toggleSentAnyway(String playthroughId) {
    if (!_sentAnyway.remove(playthroughId)) {
      _sentAnyway.add(playthroughId);
    }
    notifyListeners();
  }

  void pickPlayer(String playerId, String? uuid) {
    _pickedPlayers[playerId] = uuid;
    _match();
    notifyListeners();
  }

  void pickGame(String gameId, String? uuid) {
    _pickedGames[gameId] = uuid;
    _match();
    notifyListeners();
  }

  /// Two players of the same play can't be one person.
  List<BgStatsEntry> playersToPickFor(String playerId) {
    final companions = {
      for (final playthrough in playthroughs)
        if (playthrough.playerIds.contains(playerId)) ...playthrough.playerIds,
    }..remove(playerId);
    final taken = companions.map((id) => _players[id]?.uuid).toSet();
    return backup.players
        .where((entry) => !taken.contains(entry.uuid))
        .sortedBy((entry) => normalizeName(entry.name));
  }

  void _match() {
    // An earlier import may have left copies there, the originals are the better match
    final copiedPlayers = {for (final id in playerIds) BgStatsExporter.uuidOf('player', id)};
    final copiedGames = {
      for (final id in boardGamesById.keys) BgStatsExporter.uuidOf('game', id),
    };
    final originalGames =
        backup.games.where((entry) => !copiedGames.contains(entry.uuid)).toList();
    final gamesByUuid = {for (final entry in backup.games) entry.uuid: entry};
    _games = {
      // Expansions are exported too
      for (final game in boardGamesById.values)
        if (_findGame(game, originalGames, gamesByUuid) case final entry?) game.id: entry,
    };

    _findExistingPlays();
    _findPlayers(
      backup.players.where((entry) => !copiedPlayers.contains(entry.uuid)).toList(),
    );
  }

  BgStatsEntry? _findGame(
    BoardGameDetails game,
    List<BgStatsEntry> originals,
    Map<String, BgStatsEntry> byUuid,
  ) {
    if (_pickedGames.containsKey(game.id)) {
      final picked = _pickedGames[game.id];
      if (picked == null || byUuid.containsKey(picked)) {
        return byUuid[picked];
      }
    }

    final bggId = _bggIdOf(game);
    return originals.firstWhereOrNull((entry) => bggId > 0 && entry.bggId == bggId) ??
        originals.firstWhereOrNull((entry) =>
            (bggId == 0 || entry.bggId == 0) &&
            normalizeName(entry.name) == normalizeName(game.name)) ??
        byUuid[BgStatsExporter.uuidOf('game', game.id)];
  }

  int _bggIdOf(BoardGameDetails game) =>
      game.isCreatedByUser ? 0 : int.tryParse(game.id) ?? 0;

  /// The same game on the same day. Every play of Board Game Stats counts for one play only, so
  /// that the second one of an evening isn't lost.
  void _findExistingPlays() {
    final copies = {for (final play in playthroughs) BgStatsExporter.uuidOf('play', play.id)};
    final free = groupBy(
      backup.plays.where((play) => !copies.contains(play.uuid)),
      (play) => play.gameId,
    );
    _existingPlays = {};

    // The best matches go first
    final rules = <bool Function(Playthrough, BgStatsPlay)>[
      (play, other) => _daysBetween(play, other) == 0 && _hasSamePoints(play, other),
      (play, other) =>
          _daysBetween(play, other) == 0 &&
          play.playerIds.length == other.pointsByPlayer.length,
      (play, other) => _daysBetween(play, other) == 0,
      // Noted after midnight in one of the apps
      (play, other) => _daysBetween(play, other) == 1 && _hasSamePoints(play, other),
    ];
    for (final rule in rules) {
      for (final play in playthroughs) {
        final candidates = free[_games[play.boardGameId]?.id];
        if (candidates == null || _existingPlays.containsKey(play.id)) {
          continue;
        }

        final match = candidates.firstWhereOrNull((other) => rule(play, other));
        if (match != null) {
          candidates.remove(match);
          _existingPlays[play.id] = match;
        }
      }
    }
  }

  int _daysBetween(Playthrough play, BgStatsPlay other) {
    // Without the hours, and without the change to summer time
    DateTime dayOf(DateTime date) => DateTime.utc(date.year, date.month, date.day);
    return dayOf(play.startDate.toLocal()).difference(dayOf(other.date)).inDays.abs();
  }

  bool _hasSamePoints(Playthrough play, BgStatsPlay other) {
    final points = (_points[play.id] ?? const {}).values.nonNulls.sorted((a, b) => a.compareTo(b));
    return points.isNotEmpty &&
        play.playerIds.length == other.pointsByPlayer.length &&
        const ListEquality<double>().equals(
          points,
          other.pointsByPlayer.values.nonNulls.sorted((a, b) => a.compareTo(b)),
        );
  }

  void _findPlayers(List<BgStatsEntry> originals) {
    final byUuid = {for (final entry in backup.players) entry.uuid: entry};
    final found = <String, BgStatsEntry>{};
    final decided = <String>{};
    for (final id in playerIds) {
      if (_pickedPlayers.containsKey(id)) {
        final picked = _pickedPlayers[id];
        if (picked == null || byUuid.containsKey(picked)) {
          decided.add(id);
          if (picked != null) {
            found[id] = byUuid[picked]!;
          }
        }
      }
    }

    void find(BgStatsEntry? Function(String id) search) {
      for (final id in playerIds) {
        final entry = decided.contains(id) ? null : search(id);
        if (entry != null && !found.values.any((other) => other.uuid == entry.uuid)) {
          found[id] = entry;
          decided.add(id);
        }
      }
    }

    find((id) => id == myPlayerId
        ? originals.firstWhereOrNull((entry) => entry.id == backup.myId)
        : null);
    find((id) {
      final bggName = normalizeName(playersById[id]?.bggName ?? '');
      return bggName.isEmpty
          ? null
          : originals.firstWhereOrNull((entry) => normalizeName(entry.bggUsername) == bggName);
    });
    find((id) {
      final name = normalizeName(playersById[id]?.name ?? '');
      return name.isEmpty
          ? null
          : originals.firstWhereOrNull((entry) => normalizeName(entry.name) == name);
    });

    final certain = {...decided};
    final votes = _votesOfPoints();
    find((id) {
      final ranked = (votes[id] ?? const <int, int>{})
          .entries
          .sorted((vote, other) => other.value.compareTo(vote.value));
      return ranked.isEmpty || (ranked.length > 1 && ranked[1].value == ranked.first.value)
          ? null
          : originals.firstWhereOrNull((entry) => entry.id == ranked.first.key);
    });
    _guessedPlayers = decided.difference(certain);

    // Created by an earlier import
    find((id) => byUuid[BgStatsExporter.uuidOf('player', id)]);
    _players = found;
  }

  /// How often somebody had the same points as somebody in Board Game Stats, and nobody else had.
  Map<String, Map<int, int>> _votesOfPoints() {
    final votes = <String, Map<int, int>>{};
    for (final MapEntry(key: playthroughId, value: play) in _existingPlays.entries) {
      final points = _points[playthroughId] ?? const {};
      for (final MapEntry(key: playerId, value: score) in points.entries) {
        final same = play.pointsByPlayer.entries.where((entry) => entry.value == score).toList();
        if (score != null &&
            same.length == 1 &&
            points.values.where((other) => other == score).length == 1) {
          (votes[playerId] ??= {}).update(same.single.key, (count) => count + 1, ifAbsent: () => 1);
        }
      }
    }
    return votes;
  }
}
