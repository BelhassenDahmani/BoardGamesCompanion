import 'dart:math';

import 'package:flutter/material.dart';
import 'package:sprintf/sprintf.dart';

import '../../common/app_colors.dart';
import '../../common/app_icons.dart';
import '../../common/app_text.dart';
import '../../common/app_theme.dart';
import '../../common/dimensions.dart';
import '../../models/community/community_models.dart';
import '../../stores/community_store.dart';
import '../../stores/game_owners_store.dart';
import '../../utilities/seats_calculator.dart';
import '../../widgets/common/app_icon.dart';
import '../../widgets/common/app_menu.dart';
import '../../widgets/player/owner_widgets.dart';
import '../../widgets/player_statistics/player_statistics_row.dart';
import '../../widgets/player_statistics/statistics_card.dart';
import 'community_widgets.dart';
import 'game_table_row.dart';
import 'table_vote_page.dart';

String tableOptionLabel(TableOption option) =>
    option.gameName ?? formatTableDate(option.startsAt!);

/// The dates or games of a table with the votes of the players. The host ends the vote.
class TableVoteCard extends StatefulWidget {
  const TableVoteCard({
    required this.store,
    required this.table,
    required this.kind,
    this.ownersStore,
    super.key,
  });

  final CommunityStore store;
  final GameTable table;
  final TableVoteKind kind;
  final GameOwnersStore? ownersStore;

  @override
  State<TableVoteCard> createState() => _TableVoteCardState();
}

class _TableVoteCardState extends State<TableVoteCard> with CommunityActions {
  GameTable get _table => widget.table;
  String? get _myId => widget.store.me?.id;

  @override
  Widget build(BuildContext context) {
    final options = _table.optionsFor(widget.kind);
    final mostVotes = options.map((option) => option.voters.length).fold(0, max);
    final canVote = _table.canVote(_myId);

    return StatisticsCard(
      title: switch (widget.kind) {
        TableVoteKind.date => AppText.tableVoteDate,
        TableVoteKind.game => AppText.tableVoteGame,
      },
      children: [
        Text(
          canVote ? AppText.tableVoteHint : AppText.tableVoteOnlyPlayers,
          style: AppTheme.theme.textTheme.titleMedium,
        ),
        if (isBusy) const LinearProgressIndicator(),
        for (final option in options)
          InkWell(
            onTap: canVote && !isBusy
                ? () => run(
                      () => widget.store.vote(
                        _table,
                        option,
                        isFor: !option.hasVoteOf(_myId),
                      ),
                    )
                : null,
            child: Row(
              children: [
                Expanded(child: _row(option, mostVotes)),
                if (option.canBeWithdrawnBy(_myId))
                  IconButton(
                    icon: const AppIcon(AppIcons.delete),
                    tooltip: sprintf(AppText.tableVoteRemoveFormat, [tableOptionLabel(option)]),
                    onPressed: isBusy
                        ? null
                        : () => run(() => widget.store.withdrawOption(_table, option)),
                  ),
              ],
            ),
          ),
        if (_table.canPropose(_myId))
          PlayerStatisticsRow(
            leading: const AppIcon(AppIcons.add, color: AppColors.accentColor),
            title: switch (widget.kind) {
              TableVoteKind.date => AppText.tableProposeDate,
              TableVoteKind.game => AppText.tableProposeGame,
            },
            subtitle: AppText.tableProposeHint,
            hasSeparator: false,
            onTap: isBusy ? null : () => _propose(options),
          )
        else if (_table.hostId != _myId && _table.statusOf(_myId) == null && canVote)
          Text(AppText.tableProposeJoin, style: AppTheme.theme.textTheme.titleMedium),
        if (_table.hostId == _myId)
          Wrap(
            alignment: WrapAlignment.center,
            spacing: Dimensions.standardSpacing,
            children: [
              CommunityTextButton(
                title: AppText.tableVoteEnd,
                onPressed: isBusy ? null : () => _choose(options, mostVotes),
              ),
              CommunityTextButton(
                title: AppText.tableVoteChange,
                onPressed: isBusy
                    ? null
                    : () => openTableVotePage(
                          context,
                          store: widget.store,
                          table: _table,
                          kind: widget.kind,
                        ),
              ),
              CommunityTextButton(
                title: AppText.tableVoteStop,
                onPressed: isBusy ? null : () => _stop(),
              ),
            ],
          ),
      ],
    );
  }

  Widget _row(TableOption option, int mostVotes, {bool isChoice = false}) {
    final votes = option.voters.length;
    return PlayerStatisticsRow(
      leading: isChoice
          ? null
          : AppIcon(option.hasVoteOf(_myId) ? AppIcons.checked : AppIcons.unchecked),
      title: tableOptionLabel(option),
      subtitle: [
        if (_proposerOf(option) case final name?)
          sprintf(AppText.tableProposedByFormat, [name]),
        if (_ownersOf(option) case final owners when owners.isNotEmpty)
          sprintf(AppText.tableOwnersFormat, [owners.names]),
        if (votes == 0)
          AppText.tableVoteNobody
        else
          sprintf(
            AppText.tableVotersFormat,
            [option.voters.map((voter) => voter.name).join(', ')],
          ),
      ].join('\n'),
      value: '$votes',
      valueColor: votes > 0 && votes == mostVotes ? AppColors.greenColor : null,
    );
  }

  String? _proposerOf(TableOption option) => option.proposedBy == null
      ? null
      : option.proposedBy == _myId
          ? AppText.tableProposedByMe
          : _table.players
                  .where((player) => player.user.id == option.proposedBy)
                  .firstOrNull
                  ?.user
                  .name ??
              widget.store.user(option.proposedBy!)?.name;

  Future<void> _propose(List<TableOption> options) async {
    final option = await switch (widget.kind) {
      TableVoteKind.date => _pickDate(options),
      TableVoteKind.game => _pickGame(),
    };
    if (option == null || !mounted) {
      return;
    }

    if (options.any((other) => other.isSameAs(option))) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(AppText.tableVoteAlreadyThere)));
      return;
    }

    await run(
      () => widget.store.proposeOption(_table, option),
      successMessage: sprintf(AppText.tableProposedFormat, [tableOptionLabel(option)]),
    );
  }

  Future<TableOption?> _pickDate(List<TableOption> options) async {
    final startsAt = await pickTableDate(context, options.last.startsAt!);
    return startsAt == null ? null : TableOption.date(startsAt);
  }

  /// A game of the community, or any other one.
  Future<TableOption?> _pickGame() async {
    final games = widget.store.details(_table.communityId)?.games ?? const <CommunityGame>[];
    final isKnown = games.isEmpty
        ? false
        : await showAppMenu<bool>(
            context,
            title: AppText.tableProposeGame,
            options: [
              MenuOption(
                value: true,
                title: AppText.tableVoteAddGame,
                icon: AppIcons.search,
              ),
              MenuOption(
                value: false,
                title: AppText.tableVoteAddOtherGame,
                icon: AppIcons.add,
              ),
            ],
          );
    if (isKnown == null || !mounted) {
      return null;
    }

    if (isKnown) {
      final game = await pickCommunityGame(context, games);
      return game == null ? null : TableOption.game(game.name, gameId: game.id);
    }

    final name = await askForText(AppText.tableVoteAddOtherGame, AppText.tableGame);
    return name == null ? null : TableOption.game(name);
  }

  List<GameOwner> _ownersOf(TableOption option) => option.gameName == null
      ? const []
      : widget.ownersStore?.ownersAround(
            _table.communityId,
            option.gameName!,
            gameId: option.gameId,
          ) ??
          const [];

  Future<void> _choose(List<TableOption> options, int mostVotes) async {
    final now = DateTime.now();
    final choices = options
        .where((option) => option.startsAt?.isAfter(now) ?? true)
        .toList()
      ..sort((option, other) => other.voters.length.compareTo(option.voters.length));
    final option = await showDialog<TableOption>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(AppText.tableVoteEnd),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final choice in choices)
                InkWell(
                  onTap: () => Navigator.pop(context, choice),
                  child: _row(choice, mostVotes, isChoice: true),
                ),
            ],
          ),
        ),
        actions: [
          CommunityTextButton(title: AppText.cancel, onPressed: () => Navigator.pop(context)),
        ],
      ),
    );
    if (option != null && mounted) {
      await run(
        () => widget.store.chooseOption(_table, option, maxSeats: _maxSeatsOf(option)),
      );
    }
  }

  /// Another game may be for fewer players.
  int? _maxSeatsOf(TableOption option) {
    final games = widget.store.details(_table.communityId)?.games ?? const <CommunityGame>[];
    final game = option.gameName == null ? null : findCommunityGame(option.gameName!, games);
    return game == null ? null : calculateSeatLimit(game, games)?.seats;
  }

  Future<void> _stop() async {
    if (await confirm(AppText.tableVoteStop, AppText.tableVoteStopWarning) && mounted) {
      await run(() => widget.store.setTableOptions(_table, widget.kind, const []));
    }
  }
}
