import 'package:collection/collection.dart';
import 'package:intl/intl.dart';
import 'package:sprintf/sprintf.dart';

import '../common/app_text.dart';
import '../models/community/community_models.dart';

/// Android lets the user switch each of them off.
enum NewsChannel { invitations, myTables, newTables, plays, app }

class NewsItem {
  const NewsItem({
    required this.key,
    required this.channel,
    required this.title,
    required this.body,
    this.tableId,
  });

  factory NewsItem.fromJson(Json json) => NewsItem(
        key: json['key'] as String,
        channel: NewsChannel.values.asNameMap()[json['channel']] ?? NewsChannel.app,
        title: json['title'] as String,
        body: json['body'] as String,
        tableId: json['tableId'] as String?,
      );

  /// The same news always has the same key, so that it never shows twice.
  final String key;
  final NewsChannel channel;
  final String title;
  final String body;

  /// Opens this table when tapped.
  final String? tableId;

  Json toJson() => {
        'key': key,
        'channel': channel.name,
        'title': title,
        'body': body,
        'tableId': tableId,
      };
}

/// What the server knows, in a form that is easy to compare and to store.
class CommunityState {
  const CommunityState({
    required this.userId,
    this.requests = const {},
    this.sentRequests = const {},
    this.friends = const {},
    this.invites = const {},
    this.tables = const {},
    this.remindedTableIds = const {},
  });

  factory CommunityState.fromJson(Json json) => CommunityState(
        userId: json['userId'] as String,
        requests: (json['requests'] as Json).cast<String, String>(),
        sentRequests: (json['sentRequests'] as Json).cast<String, String>(),
        friends: (json['friends'] as Json).cast<String, String>(),
        invites: (json['invites'] as Json).cast<String, String>(),
        tables: (json['tables'] as Json).map(
          (id, table) => MapEntry(id, GameTable.fromJson(table as Json)),
        ),
        remindedTableIds: (json['remindedTableIds'] as List<dynamic>).cast<String>().toSet(),
      );

  final String userId;

  /// Names by the id of the user.
  final Map<String, String> requests;
  final Map<String, String> sentRequests;
  final Map<String, String> friends;

  /// Descriptions by the id of the community.
  final Map<String, String> invites;
  final Map<String, GameTable> tables;
  final Set<String> remindedTableIds;

  Json toJson() => {
        'userId': userId,
        'requests': requests,
        'sentRequests': sentRequests,
        'friends': friends,
        'invites': invites,
        'tables': tables.map((id, table) => MapEntry(id, table.toJson())),
        'remindedTableIds': remindedTableIds.toList(),
      };

  CommunityState withReminded(Set<String> tableIds) => CommunityState(
        userId: userId,
        requests: requests,
        sentRequests: sentRequests,
        friends: friends,
        invites: invites,
        tables: tables,
        remindedTableIds: tableIds,
      );
}

const Duration _reminderTime = Duration(hours: 24);
DateFormat get _dateFormat => DateFormat('EEE d MMM, HH:mm');

/// Compares the [state] with the [previous] one.
///
/// The first time there is nothing to compare with, so only what waits for an answer is news.
({List<NewsItem> news, CommunityState state}) findNews(
  CommunityState? previous,
  CommunityState state,
  DateTime now,
) {
  final before = previous?.userId == state.userId ? previous : null;
  final reminded = {
    for (final id in before?.remindedTableIds ?? const <String>{})
      if (state.tables.containsKey(id)) id,
  };
  final news = <NewsItem>[
    for (final request in state.requests.entries)
      if (!(before?.requests.containsKey(request.key) ?? false))
        NewsItem(
          key: 'request-${request.key}',
          channel: NewsChannel.invitations,
          title: AppText.newsFriendRequest,
          body: '${request.value} ${AppText.communityFriendRequest}',
        ),
    for (final friend in state.friends.entries)
      if (before?.sentRequests.containsKey(friend.key) ?? false)
        NewsItem(
          key: 'friend-${friend.key}',
          channel: NewsChannel.invitations,
          title: AppText.newsNewFriend,
          body: sprintf(AppText.newsNewFriendFormat, [friend.value]),
        ),
    for (final invite in state.invites.entries)
      if (!(before?.invites.containsKey(invite.key) ?? false))
        NewsItem(
          key: 'invite-${invite.key}',
          channel: NewsChannel.invitations,
          title: AppText.newsCommunityInvite,
          body: invite.value,
        ),
  ];

  for (final table in state.tables.values) {
    final tableBefore = before?.tables[table.id];
    news.addAll(_tableNews(table, tableBefore, state.userId, now, isFirstTime: before == null));

    final isComing = !table.isCancelled &&
        table.statusOf(state.userId) == TablePlayerStatus.joined &&
        table.startsAt.isAfter(now) &&
        table.startsAt.difference(now) < _reminderTime;
    if (isComing && reminded.add(table.id)) {
      news.add(_table(table, 'reminder', NewsChannel.myTables, AppText.newsReminder));
    }
  }

  return (news: news, state: state.withReminded(reminded));
}

Iterable<NewsItem> _tableNews(
  GameTable table,
  GameTable? before,
  String myId,
  DateTime now, {
  required bool isFirstTime,
}) sync* {
  if (table.startsAt.isBefore(now)) {
    return;
  }

  final status = table.statusOf(myId);
  final statusBefore = before?.statusOf(myId);
  final isHost = table.hostId == myId;
  final wasComing =
      statusBefore == TablePlayerStatus.joined || statusBefore == TablePlayerStatus.waiting;

  if (!table.isCancelled &&
      status == TablePlayerStatus.invited &&
      statusBefore != TablePlayerStatus.invited) {
    yield _table(
      table,
      // Being invited again after declining is news as well
      'invited-${before == null ? 0 : now.millisecondsSinceEpoch}',
      NewsChannel.invitations,
      sprintf(AppText.newsTableInviteFormat, [_hostOf(table)]),
    );
  }

  if (before == null) {
    if (!isFirstTime &&
        !isHost &&
        !table.isCancelled &&
        status == null &&
        table.visibility == TableVisibility.open) {
      yield _table(
        table,
        'new',
        NewsChannel.newTables,
        sprintf(AppText.newsNewTableFormat, [table.communityName]),
      );
    }
    return;
  }

  yield* _proposalNews(table, before, myId);

  if (isHost) {
    yield* _guestNews(table, before, myId);
    return;
  }

  final isConcerned = wasComing || statusBefore == TablePlayerStatus.invited;
  if (table.isCancelled) {
    if (!before.isCancelled && isConcerned) {
      yield _table(table, 'cancelled', NewsChannel.myTables, AppText.newsTableCancelled);
    }
    return;
  }

  if (wasComing && status == null) {
    yield _table(table, 'removed', NewsChannel.myTables, AppText.newsTableRemoved);
    return;
  }

  if (statusBefore == TablePlayerStatus.waiting && status == TablePlayerStatus.joined) {
    yield _table(table, 'seat', NewsChannel.myTables, AppText.newsTableSeat);
  }

  if (table.canVote(myId)) {
    for (final kind in TableVoteKind.values) {
      final options = table.optionsFor(kind);
      if (options.isNotEmpty && before.optionsFor(kind).isEmpty) {
        yield _table(
          table,
          'vote-${options.first.id}',
          status == null ? NewsChannel.newTables : NewsChannel.myTables,
          switch (kind) {
            TableVoteKind.date => AppText.newsVoteDate,
            TableVoteKind.game => AppText.newsVoteGame,
          },
        );
      }
    }
  }

  final hasChanged = table.startsAt != before.startsAt ||
      table.location != before.location ||
      table.gameName != before.gameName;
  if (hasChanged && isConcerned && status != TablePlayerStatus.declined) {
    yield _table(
      table,
      'changed-${table.startsAt.millisecondsSinceEpoch}-${table.location}-${table.gameName}',
      NewsChannel.myTables,
      AppText.newsTableChanged,
    );
  }
}

/// What the others have added to a vote. The host hears of it as well.
Iterable<NewsItem> _proposalNews(GameTable table, GameTable before, String myId) sync* {
  if (table.isCancelled || (table.hostId != myId && !table.canPropose(myId))) {
    return;
  }

  final knownIds = before.options.map((option) => option.id).toSet();
  for (final option in table.options) {
    if (option.proposedBy == null ||
        option.proposedBy == myId ||
        knownIds.contains(option.id) ||
        // The whole vote is news then
        before.optionsFor(option.kind).isEmpty) {
      continue;
    }

    final name = table.players
        .firstWhereOrNull((player) => player.user.id == option.proposedBy)
        ?.user
        .name;
    yield _table(
      table,
      'proposal-${option.id}',
      NewsChannel.myTables,
      sprintf(AppText.newsProposalFormat, [
        name ?? '?',
        option.gameName ?? _dateFormat.format(option.startsAt!),
      ]),
    );
  }
}

/// What the guests do is news for the host.
Iterable<NewsItem> _guestNews(GameTable table, GameTable before, String myId) sync* {
  if (table.isCancelled) {
    return;
  }

  for (final player in table.players) {
    final status = player.status;
    final statusBefore = before.statusOf(player.user.id);
    if (player.user.id == myId || status == statusBefore) {
      continue;
    }

    final text = switch (status) {
      // Only from the waiting list, which the host doesn't have to know about
      TablePlayerStatus.joined when statusBefore == TablePlayerStatus.waiting => null,
      TablePlayerStatus.joined => AppText.newsGuestJoinedFormat,
      TablePlayerStatus.waiting => AppText.newsGuestWaitingFormat,
      TablePlayerStatus.declined => AppText.newsGuestDeclinedFormat,
      TablePlayerStatus.invited => null,
    };
    if (text != null) {
      yield _table(
        table,
        '${status.name}-${player.user.id}',
        NewsChannel.myTables,
        sprintf(text, [player.user.name]),
      );
    }
  }

  for (final kind in TableVoteKind.values) {
    if (table.hasAllVotes(kind) && !before.hasAllVotes(kind)) {
      yield _table(
        table,
        'voted-${table.optionsFor(kind).first.id}',
        NewsChannel.myTables,
        switch (kind) {
          TableVoteKind.date => AppText.newsVoteDateDone,
          TableVoteKind.game => AppText.newsVoteGameDone,
        },
      );
    }
  }
}

NewsItem _table(GameTable table, String key, NewsChannel channel, String title) => NewsItem(
      key: 'table-${table.id}-$key',
      channel: channel,
      title: title,
      body: [
        table.gameName,
        _dateFormat.format(table.startsAt),
        if (table.location.isNotEmpty) table.location,
      ].join(', '),
      tableId: table.id,
    );

String _hostOf(GameTable table) =>
    table.players
        .firstWhereOrNull((player) => player.user.id == table.hostId)
        ?.user
        .name ??
    table.communityName;
