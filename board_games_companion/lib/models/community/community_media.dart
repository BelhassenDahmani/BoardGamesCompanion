import 'package:flutter/foundation.dart';

import 'community_models.dart';

/// A photo of a play. The picture itself is a file on the server.
@immutable
class CommunityPhoto {
  const CommunityPhoto({
    required this.id,
    required this.communityId,
    required this.user,
    required this.gameId,
    required this.gameName,
    required this.caption,
    required this.takenAt,
    required this.playerIds,
  });

  factory CommunityPhoto.fromJson(Json json) => CommunityPhoto(
        id: json['id'] as String,
        communityId: json['community_id'] as String,
        user: _userFrom(json),
        gameId: json['game_id'] as String?,
        gameName: json['game_name'] as String,
        caption: json['caption'] as String,
        takenAt: DateTime.parse(json['taken_at'] as String).toLocal(),
        playerIds: (json['player_ids'] as List<dynamic>).cast<String>().toSet(),
      );

  final String id;
  final String communityId;

  /// Who has added it.
  final CommunityUser user;
  final String? gameId;
  final String gameName;
  final String caption;
  final DateTime takenAt;

  /// The members who are in the play.
  final Set<String> playerIds;

  String get path => 'photos/$communityId/$id';
}

/// A link to a video about a game.
@immutable
class GameGuide {
  const GameGuide({
    required this.id,
    required this.gameId,
    required this.gameName,
    required this.url,
    required this.title,
    required this.language,
    required this.createdAt,
    this.communityId,
    this.user,
  });

  factory GameGuide.fromJson(Json json) => GameGuide(
        id: json['id'] as String,
        gameId: json['game_id'] as String?,
        gameName: json['game_name'] as String,
        url: json['url'] as String,
        title: json['title'] as String,
        language: json['language'] as String,
        createdAt: DateTime.parse(json['created_at'] as String).toLocal(),
        communityId: json['community_id'] as String?,
        user: json['user_id'] == null ? null : _userFrom(json),
      );

  final String id;
  final String? gameId;
  final String gameName;
  final String url;
  final String title;

  /// A language code, empty when not set.
  final String language;
  final DateTime createdAt;

  /// Null for a guide that only the user of this phone sees.
  final String? communityId;
  final CommunityUser? user;

  bool get isPrivate => communityId == null;

  GameGuide withGame(String gameId, String gameName) => GameGuide(
        id: id,
        gameId: gameId,
        gameName: gameName,
        url: url,
        title: title,
        language: language,
        createdAt: createdAt,
        communityId: communityId,
        user: user,
      );

  bool isFor(String gameId, String gameName) =>
      this.gameId == gameId || this.gameName.toLowerCase() == gameName.trim().toLowerCase();

  Json toJson() => {
        'id': id,
        'game_id': gameId,
        'game_name': gameName,
        'url': url,
        'title': title,
        'language': language,
        'created_at': createdAt.toUtc().toIso8601String(),
      };
}

/// Without a name when they have left.
CommunityUser _userFrom(Json json) =>
    CommunityUser.fromJson(json['user'] as Json?, id: json['user_id'] as String);
