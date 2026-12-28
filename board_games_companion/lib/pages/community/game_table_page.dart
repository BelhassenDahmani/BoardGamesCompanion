import 'package:flutter/material.dart';
import 'package:flutter_mobx/flutter_mobx.dart';
import 'package:sprintf/sprintf.dart';

import '../../common/app_colors.dart';
import '../../common/app_text.dart';
import '../../common/app_theme.dart';
import '../../common/dimensions.dart';
import '../../models/community/community_models.dart';
import '../../models/hive/board_game_details.dart';
import '../../models/hive/player.dart';
import '../../models/navigation/play_now_arguments.dart';
import '../../stores/board_games_store.dart';
import '../../stores/community_media_store.dart';
import '../../stores/community_plays_store.dart';
import '../../stores/community_store.dart';
import '../../stores/players_store.dart';
import '../../widgets/common/default_icon.dart';
import '../../widgets/common/elevated_icon_button.dart';
import '../../widgets/common/page_container.dart';
import '../../widgets/player_statistics/player_statistics_row.dart';
import '../../widgets/player_statistics/search_selection_page.dart';
import '../../widgets/player_statistics/statistics_card.dart';
import 'add_photos_page.dart';
import 'community_widgets.dart';
import 'game_table_form_page.dart';
import 'game_table_row.dart';

/// One planned table: who comes, and what the user can do about it.
class GameTablePage extends StatefulWidget {
  const GameTablePage({
    required this.store,
    required this.playsStore,
    required this.mediaStore,
    required this.boardGamesStore,
    required this.playersStore,
    required this.tableId,
    super.key,
  });

  static const String pageRoute = '/gameTable';

  final CommunityStore store;
  final CommunityPlaysStore playsStore;
  final CommunityMediaStore mediaStore;
  final BoardGamesStore boardGamesStore;
  final PlayersStore playersStore;
  final String tableId;

  @override
  State<GameTablePage> createState() => _GameTablePageState();
}

class _GameTablePageState extends State<GameTablePage> with CommunityActions {
  CommunityStore get _store => widget.store;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _refresh());
  }

  Future<void> _refresh() async {
    final table = _store.table(widget.tableId);
    if (table != null && mounted) {
      await run(() => _store.loadCommunity(table.communityId));
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text(AppText.tableTitle, style: AppTheme.titleTextStyle)),
        body: SafeArea(
          child: PageContainer(
            child: Observer(
              builder: (context) {
                final table = _details ?? _store.table(widget.tableId);
                return table == null
                    ? const Center(child: Text(AppText.communityClosed))
                    : RefreshIndicator(
                        onRefresh: () => _refresh(),
                        child: ListView(
                          physics: const AlwaysScrollableScrollPhysics(),
                          children: [
                            if (isBusy) const LinearProgressIndicator(),
                            ..._content(context, table),
                          ],
                        ),
                      );
              },
            ),
          ),
        ),
      );

  /// The details of the community also know about cancelled tables.
  GameTable? get _details {
    final communityId = _store.table(widget.tableId)?.communityId;
    final tables = communityId == null ? null : _store.details(communityId)?.tables;
    for (final table in tables ?? const <GameTable>[]) {
      if (table.id == widget.tableId) {
        return table;
      }
    }

    return null;
  }

  List<Widget> _content(BuildContext context, GameTable table) {
    final myId = _store.me?.id;
    final isHost = table.hostId == myId;
    final isOver = table.isOver(DateTime.now());
    final joined = table.withStatus(TablePlayerStatus.joined);
    final host = joined.where((user) => user.id == table.hostId);
    final localGame = _localGame(table);

    return [
      StatisticsCard(
        title: table.gameName,
        children: [
          PlayerStatisticsRow(
            leading: const Icon(Icons.event),
            title: formatTableDate(table.startsAt),
            value: table.isCancelled ? AppText.tableCancelled : '',
            valueColor: AppColors.redColor,
          ),
          if (table.location.isNotEmpty)
            PlayerStatisticsRow(leading: const Icon(Icons.place), title: table.location),
          PlayerStatisticsRow(
            leading: Icon(switch (table.visibility) {
              TableVisibility.open => Icons.event_seat,
              TableVisibility.closed => Icons.lock,
              TableVisibility.hidden => Icons.visibility_off,
            }),
            title: sprintf(AppText.tableSeatsFormat, [joined.length, table.seats]),
            subtitle: switch (table.visibility) {
              TableVisibility.open => AppText.tableOpenDescription,
              TableVisibility.closed => AppText.tableClosedDescription,
              TableVisibility.hidden => AppText.tableHiddenDescription,
            },
          ),
          PlayerStatisticsRow(
            leading: const Icon(Icons.groups),
            title: table.communityName,
            subtitle: host.isEmpty
                ? null
                : sprintf(AppText.tableHostFormat, [host.first.username]),
            hasSeparator: false,
          ),
          if (table.notes.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: Dimensions.standardSpacing),
              child: Text(table.notes),
            ),
        ],
      ),
      if (!isOver && !isHost) _answer(table, table.statusOf(myId)),
      if (localGame != null && !table.isCancelled)
        Center(
          child: ElevatedIconButton(
            title: AppText.tablePlay,
            icon: const DefaultIcon(Icons.casino),
            onPressed: () => Navigator.pushNamed(
              context,
              PlayNowArguments.route,
              arguments: PlayNowArguments(boardGame: localGame, players: _localPlayers(joined)),
            ),
          ),
        ),
      if (!table.isCancelled)
        Center(
          child: CommunityTextButton(
            title: AppText.photosAdd,
            onPressed: () => openAddPhotosPage(
              context,
              store: _store,
              mediaStore: widget.mediaStore,
              draft: PhotosDraft(
                communityId: table.communityId,
                gameId: table.gameId,
                gameName: table.gameName,
                takenAt: table.startsAt.isBefore(DateTime.now()) ? table.startsAt : null,
                playerIds: joined.map((user) => user.id).toSet(),
              ),
            ),
          ),
        ),
      for (final (status, title) in const [
        (TablePlayerStatus.joined, AppText.tablePlayers),
        (TablePlayerStatus.waiting, AppText.tableWaiting),
        (TablePlayerStatus.invited, AppText.tableInvitedPlayers),
        (TablePlayerStatus.declined, AppText.tableDeclined),
      ])
        if (table.withStatus(status).isNotEmpty)
          StatisticsCard(
            title: title,
            count: table.withStatus(status).length,
            children: [
              for (final user in table.withStatus(status))
                PlayerStatisticsRow(
                  leading: CommunityUserAvatar(user: user),
                  title: user.username,
                  onTap: isHost && !isOver && user.id != myId
                      ? () => _removePlayer(table, user)
                      : null,
                ),
            ],
          ),
      if (isHost && !isOver)
        StatisticsCard(
          title: AppText.tableEdit,
          children: [
            PlayerStatisticsRow(
              leading: const Icon(Icons.person_add),
              title: AppText.communityInviteMember,
              onTap: () => _invite(table),
            ),
            PlayerStatisticsRow(
              leading: const Icon(Icons.edit),
              title: AppText.tableEditTitle,
              onTap: () => Navigator.pushNamed(
                context,
                GameTableFormPage.pageRoute,
                arguments: GameTableFormArguments(communityId: table.communityId, table: table),
              ),
            ),
            PlayerStatisticsRow(
              leading: const Icon(Icons.event_busy),
              title: AppText.tableCancel,
              hasSeparator: false,
              onTap: () => _cancel(table),
            ),
          ],
        ),
    ];
  }

  Widget _answer(GameTable table, TablePlayerStatus? status) {
    final isIn = status == TablePlayerStatus.joined || status == TablePlayerStatus.waiting;
    final canJoin = !isIn && (table.visibility == TableVisibility.open || status != null);
    return Wrap(
      alignment: WrapAlignment.center,
      spacing: Dimensions.standardSpacing,
      children: [
        if (canJoin)
          ElevatedIconButton(
            title: table.freeSeats > 0 ? AppText.tableJoin : AppText.tableWait,
            icon: const DefaultIcon(Icons.event_seat),
            onPressed: isBusy ? null : () => run(() => _store.joinTable(table)),
          ),
        if (isIn || status == TablePlayerStatus.invited)
          CommunityTextButton(
            title: status == TablePlayerStatus.joined ? AppText.tableLeave : AppText.tableDecline,
            onPressed: isBusy ? null : () => run(() => _store.leaveTable(table)),
          ),
      ],
    );
  }

  Future<void> _removePlayer(GameTable table, CommunityUser user) async {
    final isConfirmed = await confirm(
      AppText.tablePlayers,
      sprintf(AppText.tableRemovePlayerFormat, [user.username]),
    );
    if (isConfirmed && mounted) {
      await run(() => _store.removeFromTable(table, user.id));
    }
  }

  Future<void> _cancel(GameTable table) async {
    if (await confirm(AppText.tableCancel, AppText.tableCancelWarning) && mounted) {
      await run(() => _store.cancelTable(table));
    }
  }

  Future<void> _invite(GameTable table) async {
    final members = _store.details(table.communityId)?.members ?? const <CommunityUser>[];
    final user = await Navigator.push<CommunityUser>(
      context,
      MaterialPageRoute<CommunityUser>(
        settings: const RouteSettings(name: SearchSelectionPage.playersPageRoute),
        builder: (_) => SearchSelectionPage<CommunityUser>(
          title: AppText.communityInviteMember,
          searchHint: AppText.communitySearchMembers,
          items: members.where((member) {
            final status = table.statusOf(member.id);
            return status == null || status == TablePlayerStatus.declined;
          }).toList(),
          nameOf: (member) => member.username,
          leadingOf: (member) => CommunityUserAvatar(user: member),
        ),
      ),
    );
    if (user != null && mounted) {
      await run(() => _store.inviteToTable(table, {user.id}));
    }
  }

  /// The same game on this phone, for logging the play.
  BoardGameDetails? _localGame(GameTable table) {
    final game = widget.boardGamesStore.allBoardGamesMap[table.gameId];
    if (game != null) {
      return game;
    }

    final name = table.gameName.toLowerCase();
    for (final boardGame in widget.boardGamesStore.allBoardGames) {
      if (boardGame.isInAnyCollection && boardGame.name.toLowerCase() == name) {
        return boardGame;
      }
    }

    return null;
  }

  /// Players of this phone who are at the table, either linked or with the same name.
  List<Player> _localPlayers(List<CommunityUser> users) {
    final usernames = users.map((user) => user.username).toSet();
    final linkedPlayers = users.map((user) => widget.playsStore.playerOf(user)?.id).toSet();
    return widget.playersStore.activePlayers
        .where((player) =>
            linkedPlayers.contains(player.id) ||
            usernames.contains(player.name?.toLowerCase()) ||
            usernames.contains(player.bggName?.toLowerCase()))
        .toList();
  }
}
