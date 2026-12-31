import 'package:flutter/foundation.dart';

import 'community_models.dart';
import 'game_champion.dart';

/// Someone in a [SharedPlay]. Only the members of the community have a [user], the others are
/// called like on the phone of whoever recorded the play.
@immutable
class SharedPlayPlayer {
  const SharedPlayPlayer({
    this.user,
    this.guestName,
    this.points,
    this.place,
    this.tie,
    this.isWinner,
    this.isFirst = false,
  });

  factory SharedPlayPlayer.fromJson(Json json) => SharedPlayPlayer(
        user: json['user_id'] == null
            ? null
            : CommunityUser.fromJson(json, id: json['user_id'] as String),
        guestName: json['name'] as String?,
        points: (json['points'] as num?)?.toDouble(),
        place: (json['place'] as num?)?.toInt(),
        tie: json['tie'] as String?,
        isWinner: json['win'] as bool?,
        isFirst: json['first'] as bool? ?? false,
      );

  final CommunityUser? user;

  /// Null for members, also when they don't share their plays.
  final String? guestName;
  final double? points;
  final int? place;

  /// The name of the ScoreTiebreakerType.
  final String? tie;

  /// Only known for co-op games.
  final bool? isWinner;
  final bool isFirst;
}

/// A note or an expansion of a [SharedPlay], on the phone where it was recorded.
@immutable
class SharedPlayDetail {
  const SharedPlayDetail({required this.id, required this.text, this.createdAt});

  factory SharedPlayDetail.fromJson(Json json) => SharedPlayDetail(
        id: json['id'] as String,
        text: json['text'] as String,
        createdAt: DateTime.tryParse(json['at'] as String? ?? '')?.toLocal(),
      );

  final String id;

  /// The name of an expansion.
  final String text;
  final DateTime? createdAt;
}

/// A play that members of a community took part in, recorded on the phone of one of them.
@immutable
class SharedPlay {
  const SharedPlay({
    required this.recorderId,
    required this.playId,
    required this.gameId,
    required this.gameName,
    required this.imageUrl,
    required this.isCoop,
    required this.isLowest,
    required this.playedAt,
    required this.duration,
    required this.players,
    this.notes,
    this.expansions,
  });

  factory SharedPlay.fromJson(Json json) => SharedPlay(
        recorderId: json['recorder_id'] as String,
        playId: json['play_id'] as String,
        gameId: json['game_id'] as String,
        gameName: json['game_name'] as String,
        imageUrl: json['image_url'] as String?,
        isCoop: json['is_coop'] as bool,
        isLowest: json['is_lowest'] as bool,
        playedAt: DateTime.parse(json['played_at'] as String).toLocal(),
        duration: Duration(seconds: json['seconds'] as int),
        players: (json['players'] as List<dynamic>)
            .map((player) => SharedPlayPlayer.fromJson(player as Json))
            .toList(),
        notes: _detailsOf(json['notes']),
        expansions: _detailsOf(json['expansions']),
      );

  final String recorderId;
  final String playId;
  final String gameId;
  final String gameName;
  final String? imageUrl;
  final bool isCoop;
  final bool isLowest;
  final DateTime playedAt;
  final Duration duration;
  final List<SharedPlayPlayer> players;

  /// Null when the server doesn't know about them yet.
  final List<SharedPlayDetail>? notes;
  final List<SharedPlayDetail>? expansions;

  static List<SharedPlayDetail>? _detailsOf(Object? json) => (json as List<dynamic>?)
      ?.map((detail) => SharedPlayDetail.fromJson(detail as Json))
      .toList();

  String get id => '$recorderId-$playId';

  int get year => playedAt.year;

  int get numberOfMembers => players.where((player) => player.user != null).length;
}

@immutable
class CommunityPlays {
  const CommunityPlays({
    required this.isShared,
    required this.plays,
    this.championsByYear = const {},
  });

  /// Whether the user lets the others see their plays.
  final bool isShared;
  final List<SharedPlay> plays;

  /// The crowns start again every first of January. By the championKeyOf the name of the game.
  /// The ones of all time are at null.
  final Map<int?, Map<String, GameChampion>> championsByYear;

  /// Who wears the crowns now.
  Map<String, GameChampion> get champions => championsByYear[DateTime.now().year] ?? const {};

  /// Newest first, always with the current one.
  List<int> get years =>
      ({DateTime.now().year, for (final play in plays) play.year}.toList()..sort())
          .reversed
          .toList();
}
