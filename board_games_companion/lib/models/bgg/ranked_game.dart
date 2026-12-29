import 'package:flutter/foundation.dart';

import '../hive/board_game_details.dart';

/// What BGG says about a game, enough to list and to filter it.
@immutable
class RankedGame {
  const RankedGame({
    required this.id,
    required this.name,
    this.thumbnailUrl,
    this.imageUrl,
    this.year,
    this.rank,
    this.rating,
    this.weight,
    this.minPlayers,
    this.maxPlayers,
    this.minMinutes,
    this.maxMinutes,
    this.isCoop,
  });

  factory RankedGame.fromJson(Map<String, dynamic> json) => RankedGame(
        id: json['id'] as String,
        name: json['name'] as String,
        thumbnailUrl: json['thumbnailUrl'] as String?,
        imageUrl: json['imageUrl'] as String?,
        year: json['year'] as int?,
        rank: json['rank'] as int?,
        rating: (json['rating'] as num?)?.toDouble(),
        weight: (json['weight'] as num?)?.toDouble(),
        minPlayers: json['minPlayers'] as int?,
        maxPlayers: json['maxPlayers'] as int?,
        minMinutes: json['minMinutes'] as int?,
        maxMinutes: json['maxMinutes'] as int?,
        isCoop: json['isCoop'] as bool?,
      );

  final String id;
  final String name;
  final String? thumbnailUrl;
  final String? imageUrl;
  final int? year;
  final int? rank;

  /// Out of 10.
  final double? rating;

  /// Complexity from 1 to 5.
  final double? weight;
  final int? minPlayers;
  final int? maxPlayers;
  final int? minMinutes;
  final int? maxMinutes;

  /// Null when unknown.
  final bool? isCoop;

  RankedGame withRank(int? rank) => RankedGame(
        id: id,
        name: name,
        thumbnailUrl: thumbnailUrl,
        imageUrl: imageUrl,
        year: year,
        rank: rank,
        rating: rating,
        weight: weight,
        minPlayers: minPlayers,
        maxPlayers: maxPlayers,
        minMinutes: minMinutes,
        maxMinutes: maxMinutes,
        isCoop: isCoop,
      );

  BoardGameDetails toBoardGame() => BoardGameDetails(
        id: id,
        name: name,
        thumbnailUrl: thumbnailUrl,
        imageUrl: imageUrl,
        yearPublished: year,
        rating: rating,
        avgWeight: weight,
        minPlayers: minPlayers,
        maxPlayers: maxPlayers,
        minPlaytime: minMinutes,
        maxPlaytime: maxMinutes,
      );

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'name': name,
        'thumbnailUrl': thumbnailUrl,
        'imageUrl': imageUrl,
        'year': year,
        'rank': rank,
        'rating': rating,
        'weight': weight,
        'minPlayers': minPlayers,
        'maxPlayers': maxPlayers,
        'minMinutes': minMinutes,
        'maxMinutes': maxMinutes,
        'isCoop': isCoop,
      };
}
