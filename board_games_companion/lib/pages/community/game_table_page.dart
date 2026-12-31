import 'dart:math';

import 'package:collection/collection.dart';
import 'package:flutter/material.dart';
import 'package:flutter_mobx/flutter_mobx.dart';
import 'package:sprintf/sprintf.dart';

import '../../common/app_colors.dart';
import '../../common/app_icons.dart';
import '../../common/app_text.dart';
import '../../common/app_theme.dart';
import '../../common/dimensions.dart';
import '../../extensions/string_extensions.dart';
import '../../models/community/community_models.dart';
import '../../models/community/game_champion.dart';
import '../../models/hive/board_game_details.dart';
import '../../models/hive/player.dart';
import '../../models/navigation/play_now_arguments.dart';
import '../../stores/board_games_store.dart';
import '../../stores/community_media_store.dart';
import '../../stores/community_plays_store.dart';
import '../../stores/community_store.dart';
import '../../stores/game_owners_store.dart';
import '../../stores/players_store.dart';
import '../../widgets/common/app_icon.dart';
import '../../widgets/common/default_icon.dart';
import '../../widgets/common/elevated_icon_button.dart';
import '../../widgets/common/page_container.dart';
import '../../widgets/player_statistics/player_statistics_row.dart';
import '../../widgets/player_statistics/search_selection_page.dart';
import '../../widgets/player_statistics/statistics_card.dart';
import 'add_photos_page.dart';
import 'champion_widgets.dart';
import 'community_widgets.dart';
import 'game_table_form_page.dart';
import 'game_table_row.dart';
import 'seats_view.dart';
import 'table_owners_row.dart';
import 'table_vote_card.dart';
import 'table_vote_page.dart';

/// One planned table: who comes, and what the user can do about it.
class GameTablePage extends StatefulWidget {
  const GameTablePage({
    required this.store,
    required this.playsStore,
    required this.mediaStore,
    required this.boardGamesStore,
    required this.playersStore,
    required this.tableId,
    this.ownersStore,
    super.key,
  });

  static const String pageRoute = '/gameTable';

  final CommunityStore store;
  final CommunityPlaysStore playsStore;
  final CommunityMediaStore mediaStore;
  final BoardGamesStore boardGamesStore;
  final PlayersStore playersStore;
  final String tableId;
  final GameOwnersStore? ownersStore;

  @override
  State<GameTablePage> createState() => _GameTablePageState();
}

class _GameTablePageState extends State<GameTablePage> with CommunityActions {
  static const double _maxSeatsWidth = 380;
  static const double _seatsHeight = 290;

  CommunityStore get _store => widget.store;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _refresh());
  }

  Future<void> _refresh() async {
    final table = _store.table(widget.tableId);
    if (table != null && mounted) {
      await run(() async {
        await _store.loadCommunity(table.communityId);
        // The crown of the game
        await widget.playsStore.load(table.communityId);
      });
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
                    ? Center(child: Text(AppText.communityClosed))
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
    final champion = widget.playsStore.championOf(table.communityId, table.gameName);

    return [
      StatisticsCard(
        title: table.gameName,
        children: [
          _seats(table, joined, champion, canTake: !isOver && _canJoin(table)),
          if (champion != null) ChampionRow(champion: champion, playsStore: widget.playsStore),
          if (widget.ownersStore != null && !isOver)
            TableOwnersRow(
              ownersStore: widget.ownersStore!,
              communityId: table.communityId,
              gameName: table.gameName,
              gameId: table.gameId,
              players: joined,
            ),
          PlayerStatisticsRow(
            leading: const AppIcon(AppIcons.calendar),
            title: formatTableDate(table.startsAt),
            value: table.isCancelled ? AppText.tableCancelled : '',
            valueColor: AppColors.redColor,
          ),
          if (table.location.isNotEmpty)
            PlayerStatisticsRow(leading: const AppIcon(AppIcons.place), title: table.location),
          PlayerStatisticsRow(
            leading: AppIcon(switch (table.visibility) {
              TableVisibility.open => AppIcons.table,
              TableVisibility.closed => AppIcons.closed,
              TableVisibility.hidden => AppIcons.hidden,
            }),
            title: _visibilityLabel(table.visibility),
            subtitle: switch (table.visibility) {
              TableVisibility.open => AppText.tableOpenDescription,
              TableVisibility.closed => AppText.tableClosedDescription,
              TableVisibility.hidden => AppText.tableHiddenDescription,
            },
          ),
          PlayerStatisticsRow(
            leading: const AppIcon(AppIcons.community),
            title: table.communityName,
            subtitle: host.isEmpty
                ? null
                : sprintf(AppText.tableHostFormat, [host.first.name]),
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
      if (!isOver)
        for (final kind in TableVoteKind.values)
          if (table.optionsFor(kind).isNotEmpty)
            TableVoteCard(
              key: ValueKey(kind),
              store: _store,
              table: table,
              kind: kind,
              ownersStore: widget.ownersStore,
            ),
      if ((localGame != null || table.gameId != null) && !table.isCancelled)
        Center(
          child: ElevatedIconButton(
            title: AppText.tablePlay,
            icon: const DefaultIcon(AppIcons.play),
            onPressed: () => _play(table, localGame, joined),
          ),
        ),
      if (!table.isCancelled && table.startsAt.isBefore(DateTime.now()))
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
                takenAt: table.startsAt,
                playerIds: joined.map((user) => user.id).toSet(),
              ),
            ),
          ),
        ),
      for (final (status, title) in [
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
                  title: user.name,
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
              leading: const AppIcon(AppIcons.invite),
              title: AppText.communityInviteMember,
              onTap: () => _invite(table),
            ),
            for (final (kind, icon, title) in [
              (TableVoteKind.date, AppIcons.calendar, AppText.tableVoteLetVoteDate),
              (TableVoteKind.game, AppIcons.games, AppText.tableVoteLetVoteGame),
            ])
              if (table.optionsFor(kind).isEmpty)
                PlayerStatisticsRow(
                  leading: AppIcon(icon),
                  title: title,
                  onTap: () =>
                      openTableVotePage(context, store: _store, table: table, kind: kind),
                ),
            PlayerStatisticsRow(
              leading: const AppIcon(AppIcons.edit),
              title: AppText.tableEditTitle,
              onTap: () => Navigator.pushNamed(
                context,
                GameTableFormPage.pageRoute,
                arguments: GameTableFormArguments(communityId: table.communityId, table: table),
              ),
            ),
            PlayerStatisticsRow(
              leading: const AppIcon(AppIcons.cancelledDate),
              title: AppText.tableCancel,
              hasSeparator: false,
              onTap: () => _cancel(table),
            ),
          ],
        ),
    ];
  }

  bool _canJoin(GameTable table) {
    final status = table.statusOf(_store.me?.id);
    return table.hostId != _store.me?.id &&
        status != TablePlayerStatus.joined &&
        status != TablePlayerStatus.waiting &&
        (table.visibility == TableVisibility.open || status != null);
  }

  Widget _seats(
    GameTable table,
    List<CommunityUser> joined,
    GameChampion? champion, {
    required bool canTake,
  }) =>
      Column(
        children: [
          LayoutBuilder(
            builder: (_, constraints) => Opacity(
              opacity: table.isCancelled ? 0.4 : 1,
              child: SeatsView(
                size: Size(min(constraints.maxWidth, _maxSeatsWidth), _seatsHeight),
                seats: table.seats,
                players: joined,
                hostId: table.hostId,
                myId: _store.me?.id,
                gameId: table.gameId ?? table.id,
                imageUrl: _store.imageUrlOf(table),
                hasNames: true,
                championId: champion?.user.id,
                onFreeSeatTap:
                    canTake && !isBusy ? () => run(() => _store.joinTable(table)) : null,
              ),
            ),
          ),
          const SizedBox(height: Dimensions.standardSpacing),
          Text(
            [
              sprintf(AppText.tableSeatsFormat, [joined.length, table.seats]),
              if (canTake && table.freeSeats > 0) AppText.tableTapSeat,
            ].join('\n'),
            textAlign: TextAlign.center,
            style: AppTheme.theme.textTheme.titleMedium,
          ),
        ],
      );

  String _visibilityLabel(TableVisibility visibility) => switch (visibility) {
        TableVisibility.open => AppText.tableOpen,
        TableVisibility.closed => AppText.tableClosed,
        TableVisibility.hidden => AppText.tableHidden,
      };

  Widget _answer(GameTable table, TablePlayerStatus? status) {
    final isIn = status == TablePlayerStatus.joined || status == TablePlayerStatus.waiting;
    return Wrap(
      alignment: WrapAlignment.center,
      spacing: Dimensions.standardSpacing,
      children: [
        if (_canJoin(table))
          ElevatedIconButton(
            title: table.freeSeats > 0 ? AppText.tableJoin : AppText.tableWait,
            icon: const DefaultIcon(AppIcons.table),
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
      sprintf(AppText.tableRemovePlayerFormat, [user.name]),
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
          nameOf: (member) => member.name,
          leadingOf: (member) => CommunityUserAvatar(user: member),
        ),
      ),
    );
    if (user != null && mounted) {
      await run(() => _store.inviteToTable(table, {user.id}));
    }
  }

  /// Nobody but the owner may have the game on their phone.
  Future<void> _play(GameTable table, BoardGameDetails? localGame, List<CommunityUser> joined) async {
    final boardGame = localGame ??
        await widget.playsStore.gameToPlay(
          _store.details(table.communityId)?.games.firstWhereOrNull((game) =>
                  game.ids.contains(table.gameId) ||
                  normalizeName(game.name) == normalizeName(table.gameName)) ??
              CommunityGame(id: table.gameId!, name: table.gameName, owners: const []),
        );
    if (mounted) {
      await Navigator.pushNamed(
        context,
        PlayNowArguments.route,
        arguments: PlayNowArguments(boardGame: boardGame, players: _localPlayers(joined)),
      );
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
    final usernames =
        users.expand((user) => [user.username, user.name.toLowerCase()]).toSet();
    final linkedPlayers = users.map((user) => widget.playsStore.playerOf(user)?.id).toSet();
    return widget.playersStore.activePlayers
        .where((player) =>
            linkedPlayers.contains(player.id) ||
            usernames.contains(player.name?.toLowerCase()) ||
            usernames.contains(player.bggName?.toLowerCase()))
        .toList();
  }
}
