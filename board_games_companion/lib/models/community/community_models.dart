import 'package:flutter/foundation.dart';

typedef Json = Map<String, dynamic>;

@immutable
class CommunityUser {
  const CommunityUser({
    required this.id,
    required this.username,
    this.displayName,
    this.pictureId,
  });

  /// The profile comes without an id when the row around it already has it.
  factory CommunityUser.fromJson(Json? json, {String? id}) => CommunityUser(
        id: id ?? json!['id'] as String,
        username: json?['username'] as String? ?? '?',
        displayName: json?['display_name'] as String?,
        pictureId: json?['picture_id'] as String?,
      );

  final String id;

  /// Unique, friends are found by it.
  final String username;

  /// What the user wants to be called, null until they have chosen.
  final String? displayName;

  /// Changes together with the photo, null without one.
  final String? pictureId;

  bool get hasDisplayName => displayName != null && displayName != username;

  String get name => displayName ?? username;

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
    this.canShareAllPlays = false,
    this.sharesAllPlays,
    this.pictureId,
    this.members = const [],
  });

  final String id;
  final String name;
  final String ownerId;

  /// Whether the user shows their own games to this community.
  final bool sharesGames;

  /// Whether the server knows about it already.
  final bool canShareAllPlays;

  /// Whether the user also shows the plays without other members. Null until they were asked.
  final bool? sharesAllPlays;

  /// The logo, null without one.
  final String? pictureId;
  final List<CommunityUser> members;
}

@immutable
class CommunityInvite {
  const CommunityInvite({
    required this.communityId,
    required this.communityName,
    required this.invitedBy,
    this.pictureId,
  });

  final String communityId;
  final String communityName;
  final String invitedBy;
  final String? pictureId;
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
    this.ids = const {},
    this.baseGameIds = const {},
  });

  final String id;
  final String name;
  final List<CommunityUser> owners;
  final int? minPlayers;
  final int? maxPlayers;
  final int? minutes;
  final bool isExpansion;
  final String? imageUrl;

  /// All ids of the game, as the ones created by hand have another id on every phone.
  final Set<String> ids;

  /// The games that this expansion was linked to by hand.
  final Set<String> baseGameIds;

  /// Games created by hand say one player when nobody has set it.
  bool get hasMaxPlayers => (maxPlayers ?? 0) > 1;

  bool isFor(int numberOfPlayers) =>
      (minPlayers == null || minPlayers! <= numberOfPlayers) &&
      (maxPlayers == null || maxPlayers! >= numberOfPlayers);
}

enum TableVisibility { open, closed, hidden }

enum TablePlayerStatus { joined, waiting, invited, declined }

/// What the players of a table can vote for.
enum TableVoteKind { date, game }

/// One of the dates or games to vote for. Has no [id] until the server knows it.
@immutable
class TableOption {
  const TableOption.date(
    DateTime this.startsAt, {
    this.id = '',
    this.voters = const [],
    this.proposedBy,
  })
      : kind = TableVoteKind.date,
        gameId = null,
        gameName = null;

  const TableOption.game(
    String this.gameName, {
    this.gameId,
    this.id = '',
    this.voters = const [],
    this.proposedBy,
  })  : kind = TableVoteKind.game,
        startsAt = null;

  factory TableOption.fromJson(Json json) {
    final id = json['id'] as String;
    final voters = [
      for (final vote in (json['votes'] as List<dynamic>).cast<Json>())
        CommunityUser.fromJson(vote['profile'] as Json?, id: vote['user_id'] as String),
    ];
    return json['kind'] == TableVoteKind.date.name
        ? TableOption.date(
            DateTime.parse(json['starts_at'] as String).toLocal(),
            id: id,
            voters: voters,
            proposedBy: json['proposed_by'] as String?,
          )
        : TableOption.game(
            json['game_name'] as String,
            gameId: json['game_id'] as String?,
            id: id,
            voters: voters,
            proposedBy: json['proposed_by'] as String?,
          );
  }

  Json toJson() => {
        'id': id,
        'kind': kind.name,
        'starts_at': startsAt?.toUtc().toIso8601String(),
        'game_id': gameId,
        'game_name': gameName,
        'proposed_by': proposedBy,
        'votes': [
          for (final voter in voters)
            {
              'user_id': voter.id,
              'profile': {'username': voter.username, 'display_name': voter.displayName},
            },
        ],
      };

  final String id;
  final TableVoteKind kind;
  final DateTime? startsAt;
  final String? gameId;
  final String? gameName;
  final List<CommunityUser> voters;

  /// The id of the player who has added it, null for the choices of the host.
  final String? proposedBy;

  /// A proposal can be taken back until somebody else votes for it.
  bool canBeWithdrawnBy(String? userId) =>
      proposedBy != null &&
      proposedBy == userId &&
      voters.every((voter) => voter.id == userId);

  bool hasVoteOf(String? userId) => voters.any((voter) => voter.id == userId);

  /// Whether voting for either of them would be the same.
  bool isSameAs(TableOption other) =>
      kind == other.kind &&
      (startsAt?.isAtSameMomentAs(other.startsAt!) ??
          gameName!.toLowerCase() == other.gameName!.toLowerCase());
}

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
    this.options = const [],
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
              user: CommunityUser.fromJson(
                player['profile'] as Json?,
                id: player['user_id'] as String,
              ),
              status: TablePlayerStatus.values.byName(player['status'] as String),
            ),
        ],
        options: [
          for (final option in (json['options'] as List<dynamic>? ?? const []).cast<Json>())
            TableOption.fromJson(option),
        ],
      );

  /// The other way around, in the form of the server.
  Json toJson() => {
        'id': id,
        'community_id': communityId,
        'community': {'name': communityName},
        'host_id': hostId,
        'game_id': gameId,
        'game_name': gameName,
        'starts_at': startsAt.toUtc().toIso8601String(),
        'location': location,
        'notes': notes,
        'seats': seats,
        'visibility': visibility.name,
        'is_cancelled': isCancelled,
        'players': [
          for (final player in players)
            {
              'user_id': player.user.id,
              'status': player.status.name,
              'profile': {
                'username': player.user.username,
                'display_name': player.user.displayName,
              },
            },
        ],
        'options': [for (final option in options) option.toJson()],
      };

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

  /// Empty when there is nothing to vote for.
  final List<TableOption> options;

  List<TableOption> optionsFor(TableVoteKind kind) =>
      options.where((option) => option.kind == kind).toList();

  /// Whoever isn't coming has no say, and strangers only have one at open tables.
  bool canVote(String? userId) => switch (statusOf(userId)) {
        TablePlayerStatus.declined => false,
        null => visibility == TableVisibility.open,
        _ => true,
      };

  /// The host changes the vote in another way.
  bool canPropose(String? userId) {
    final status = statusOf(userId);
    return userId != hostId && status != null && status != TablePlayerStatus.declined;
  }

  /// Whether all guests who may come have voted.
  bool hasAllVotes(TableVoteKind kind) {
    final options = optionsFor(kind);
    final guests = players.where((player) =>
        player.user.id != hostId && player.status != TablePlayerStatus.declined);
    return options.isNotEmpty &&
        guests.isNotEmpty &&
        guests.every((guest) => options.any((option) => option.hasVoteOf(guest.user.id)));
  }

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
