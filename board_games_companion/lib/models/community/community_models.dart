import 'package:flutter/foundation.dart';

typedef Json = Map<String, dynamic>;

@immutable
class CommunityUser {
  const CommunityUser({required this.id, required this.username});

  factory CommunityUser.fromJson(Json json) =>
      CommunityUser(id: json['id'] as String, username: json['username'] as String);

  final String id;
  final String username;

  @override
  bool operator ==(Object other) => other is CommunityUser && other.id == id;

  @override
  int get hashCode => id.hashCode;
}

@immutable
class Friendship {
  const Friendship({
    required this.user,
    required this.isAccepted,
    required this.isSentByMe,
  });

  final CommunityUser user;
  final bool isAccepted;
  final bool isSentByMe;
}

@immutable
class Community {
  const Community({
    required this.id,
    required this.name,
    required this.ownerId,
    required this.sharesGames,
  });

  final String id;
  final String name;
  final String ownerId;

  /// Whether the user shows their own games to this community.
  final bool sharesGames;
}

@immutable
class CommunityInvite {
  const CommunityInvite({
    required this.communityId,
    required this.communityName,
    required this.invitedBy,
  });

  final String communityId;
  final String communityName;
  final String invitedBy;
}

/// A game with everyone in the community who owns it.
@immutable
class CommunityGame {
  const CommunityGame({
    required this.id,
    required this.name,
    required this.owners,
    this.minPlayers,
    this.maxPlayers,
    this.minutes,
    this.isExpansion = false,
    this.imageUrl,
  });

  final String id;
  final String name;
  final List<CommunityUser> owners;
  final int? minPlayers;
  final int? maxPlayers;
  final int? minutes;
  final bool isExpansion;
  final String? imageUrl;

  bool isFor(int numberOfPlayers) =>
      (minPlayers == null || minPlayers! <= numberOfPlayers) &&
      (maxPlayers == null || maxPlayers! >= numberOfPlayers);
}

enum TableVisibility { open, closed, hidden }

enum TablePlayerStatus { joined, waiting, invited, declined }

@immutable
class TablePlayer {
  const TablePlayer({required this.user, required this.status});

  final CommunityUser user;
  final TablePlayerStatus status;
}

/// A game planned for a given day, with a number of seats.
@immutable
class GameTable {
  const GameTable({
    required this.id,
    required this.communityId,
    required this.communityName,
    required this.hostId,
    required this.gameId,
    required this.gameName,
    required this.startsAt,
    required this.location,
    required this.notes,
    required this.seats,
    required this.visibility,
    required this.isCancelled,
    required this.players,
  });

  factory GameTable.fromJson(Json json) => GameTable(
        id: json['id'] as String,
        communityId: json['community_id'] as String,
        communityName: (json['community'] as Json?)?['name'] as String? ?? '',
        hostId: json['host_id'] as String,
        gameId: json['game_id'] as String?,
        gameName: json['game_name'] as String,
        startsAt: DateTime.parse(json['starts_at'] as String).toLocal(),
        location: json['location'] as String,
        notes: json['notes'] as String,
        seats: json['seats'] as int,
        visibility: TableVisibility.values.byName(json['visibility'] as String),
        isCancelled: json['is_cancelled'] as bool,
        players: [
          for (final player in (json['players'] as List<dynamic>).cast<Json>())
            TablePlayer(
              user: CommunityUser(
                id: player['user_id'] as String,
                username: (player['profile'] as Json?)?['username'] as String? ?? '?',
              ),
              status: TablePlayerStatus.values.byName(player['status'] as String),
            ),
        ],
      );

  /// Long enough for a table to stay listed while it is being played.
  static const Duration _duration = Duration(hours: 12);

  final String id;
  final String communityId;
  final String communityName;
  final String hostId;
  final String? gameId;
  final String gameName;
  final DateTime startsAt;
  final String location;
  final String notes;
  final int seats;
  final TableVisibility visibility;
  final bool isCancelled;
  final List<TablePlayer> players;

  List<CommunityUser> withStatus(TablePlayerStatus status) =>
      players.where((player) => player.status == status).map((player) => player.user).toList();

  int get freeSeats => seats - withStatus(TablePlayerStatus.joined).length;

  bool isOver(DateTime now) => isCancelled || startsAt.add(_duration).isBefore(now);

  TablePlayerStatus? statusOf(String? userId) {
    for (final player in players) {
      if (player.user.id == userId) {
        return player.status;
      }
    }

    return null;
  }
}

/// Everything about one community.
@immutable
class CommunityDetails {
  const CommunityDetails({
    required this.members,
    required this.invited,
    required this.games,
    required this.tables,
    required this.code,
  });

  final List<CommunityUser> members;
  final List<CommunityUser> invited;
  final List<CommunityGame> games;
  final List<GameTable> tables;

  /// Only the owner knows it.
  final String? code;
}
