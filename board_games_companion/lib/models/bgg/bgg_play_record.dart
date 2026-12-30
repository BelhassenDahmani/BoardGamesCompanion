import 'package:flutter/foundation.dart';

/// A play as logged on BGG, together with everyone who took part in it.
@immutable
class BggPlayRecord {
  const BggPlayRecord({
    required this.id,
    required this.boardGameId,
    required this.boardGameName,
    required this.date,
    required this.players,
    this.playtimeInMinutes = 0,
    this.quantity = 1,
  });

  factory BggPlayRecord.fromJson(Map<String, dynamic> json) => BggPlayRecord(
        id: json['id'] as int,
        boardGameId: json['boardGameId'] as String,
        boardGameName: json['boardGameName'] as String,
        date: DateTime.parse(json['date'] as String),
        playtimeInMinutes: json['playtimeInMinutes'] as int? ?? 0,
        quantity: json['quantity'] as int? ?? 1,
        players: (json['players'] as List<dynamic>)
            .map((player) => BggRecordPlayer.fromJson(player as Map<String, dynamic>))
            .toList(),
      );

  final int id;
  final String boardGameId;
  final String boardGameName;

  /// BGG only keeps the day, the time is always noon.
  final DateTime date;
  final int playtimeInMinutes;

  /// BGG lets log several plays at once.
  final int quantity;
  final List<BggRecordPlayer> players;

  BggPlayRecord withGame(String boardGameId, String boardGameName) => BggPlayRecord(
        id: id,
        boardGameId: boardGameId,
        boardGameName: boardGameName,
        date: date,
        players: players,
        playtimeInMinutes: playtimeInMinutes,
        quantity: quantity,
      );

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'boardGameId': boardGameId,
        'boardGameName': boardGameName,
        'date': date.toIso8601String(),
        'playtimeInMinutes': playtimeInMinutes,
        'quantity': quantity,
        'players': players.map((player) => player.toJson()).toList(),
      };
}

@immutable
class BggRecordPlayer {
  const BggRecordPlayer({
    required this.name,
    this.username,
    this.score,
    this.isWinner = false,
  });

  factory BggRecordPlayer.fromJson(Map<String, dynamic> json) => BggRecordPlayer(
        name: json['name'] as String,
        username: json['username'] as String?,
        score: (json['score'] as num?)?.toDouble(),
        isWinner: json['isWinner'] as bool? ?? false,
      );

  final String name;
  final String? username;
  final double? score;
  final bool isWinner;

  Map<String, dynamic> toJson() => <String, dynamic>{
        'name': name,
        if (username != null) 'username': username,
        if (score != null) 'score': score,
        if (isWinner) 'isWinner': isWinner,
      };
}
