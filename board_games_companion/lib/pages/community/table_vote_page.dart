import 'package:flutter/material.dart';
import 'package:sprintf/sprintf.dart';

import '../../common/app_icons.dart';
import '../../common/app_text.dart';
import '../../common/app_theme.dart';
import '../../common/dimensions.dart';
import '../../models/community/community_models.dart';
import '../../stores/community_store.dart';
import '../../widgets/common/app_icon.dart';
import '../../widgets/common/default_icon.dart';
import '../../widgets/common/elevated_icon_button.dart';
import '../../widgets/common/page_container.dart';
import '../../widgets/player_statistics/player_statistics_row.dart';
import '../../widgets/player_statistics/statistics_card.dart';
import 'community_widgets.dart';
import 'table_vote_card.dart';

Future<void> openTableVotePage(
  BuildContext context, {
  required CommunityStore store,
  required GameTable table,
  required TableVoteKind kind,
}) =>
    Navigator.push<void>(
      context,
      MaterialPageRoute<void>(
        settings: const RouteSettings(name: TableVotePage.pageRoute),
        builder: (_) => TableVotePage(store: store, table: table, kind: kind),
      ),
    );

/// Returns null when cancelled, or when the date has passed.
Future<DateTime?> pickTableDate(BuildContext context, DateTime initialDate) async {
  final messenger = ScaffoldMessenger.of(context);
  final now = DateTime.now();
  final date = await showDatePicker(
    context: context,
    initialDate: initialDate.isBefore(now) ? now : initialDate,
    firstDate: now,
    lastDate: DateTime(now.year + 1, now.month, now.day),
  );
  if (date == null || !context.mounted) {
    return null;
  }

  final time = await showTimePicker(
    context: context,
    initialTime: TimeOfDay.fromDateTime(initialDate),
  );
  if (time == null) {
    return null;
  }

  final startsAt = DateTime(date.year, date.month, date.day, time.hour, time.minute);
  if (startsAt.isBefore(now)) {
    messenger.showSnackBar(SnackBar(content: Text(AppText.tableNeedsFuture)));
    return null;
  }

  return startsAt;
}

/// The host picks what the players can vote for.
class TableVotePage extends StatefulWidget {
  const TableVotePage({
    required this.store,
    required this.table,
    required this.kind,
    super.key,
  });

  static const String pageRoute = '/tableVote';

  final CommunityStore store;
  final GameTable table;
  final TableVoteKind kind;

  @override
  State<TableVotePage> createState() => _TableVotePageState();
}

class _TableVotePageState extends State<TableVotePage> with CommunityActions {
  static const int _minOptions = 2;
  static const int _maxOptions = 20;

  late final List<TableOption> _options = _initialOptions();
  late final Set<String> _knownIds = _options.map((option) => option.id).toSet();

  @override
  void initState() {
    super.initState();
    _knownIds;
  }

  /// A new vote starts with what was planned.
  List<TableOption> _initialOptions() {
    final options = widget.table.optionsFor(widget.kind);
    if (options.isNotEmpty) {
      return options;
    }

    return [
      switch (widget.kind) {
        TableVoteKind.date => TableOption.date(widget.table.startsAt),
        TableVoteKind.game =>
          TableOption.game(widget.table.gameName, gameId: widget.table.gameId),
      },
    ];
  }

  @override
  Widget build(BuildContext context) {
    final canAdd = _options.length < _maxOptions;
    final games = widget.store.details(widget.table.communityId)?.games ?? const <CommunityGame>[];
    final title = switch (widget.kind) {
      TableVoteKind.date => AppText.tableVoteDate,
      TableVoteKind.game => AppText.tableVoteGame,
    };

    return Scaffold(
      appBar: AppBar(title: Text(title, style: AppTheme.titleTextStyle)),
      body: SafeArea(
        child: PageContainer(
          child: ListView(
            children: [
              if (isBusy) const LinearProgressIndicator(),
              StatisticsCard(
                title: title,
                count: _options.length,
                children: [
                  for (final option in _options)
                    Row(
                      children: [
                        Expanded(child: PlayerStatisticsRow(title: tableOptionLabel(option))),
                        IconButton(
                          icon: const AppIcon(AppIcons.delete),
                          tooltip:
                              sprintf(AppText.tableVoteRemoveFormat, [tableOptionLabel(option)]),
                          onPressed: () => setState(() => _options.remove(option)),
                        ),
                      ],
                    ),
                  if (canAdd && widget.kind == TableVoteKind.date)
                    PlayerStatisticsRow(
                      title: AppText.tableVoteAddDate,
                      leading: const AppIcon(AppIcons.add),
                      hasSeparator: false,
                      onTap: () => _addDate(),
                    ),
                  if (canAdd && widget.kind == TableVoteKind.game) ...[
                    if (games.isNotEmpty)
                      PlayerStatisticsRow(
                        title: AppText.tableVoteAddGame,
                        leading: const AppIcon(AppIcons.search),
                        onTap: () => _pickGame(games),
                      ),
                    PlayerStatisticsRow(
                      title: AppText.tableVoteAddOtherGame,
                      leading: const AppIcon(AppIcons.add),
                      hasSeparator: false,
                      onTap: () => _typeGame(),
                    ),
                  ],
                ],
              ),
              Padding(
                padding: const EdgeInsets.all(Dimensions.doubleStandardSpacing),
                child: Center(
                  child: ElevatedIconButton(
                    title: AppText.communitySave,
                    icon: const DefaultIcon(AppIcons.check),
                    onPressed: isBusy ? null : () => _save(),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _addDate() async {
    final startsAt = await pickTableDate(
      context,
      _options.isEmpty ? widget.table.startsAt : _options.last.startsAt!,
    );
    if (startsAt != null && mounted) {
      _add(TableOption.date(startsAt));
    }
  }

  Future<void> _pickGame(List<CommunityGame> games) async {
    final game = await pickCommunityGame(context, games);
    if (game != null && mounted) {
      _add(TableOption.game(game.name, gameId: game.id));
    }
  }

  Future<void> _typeGame() async {
    final name = await askForText(AppText.tableVoteAddOtherGame, AppText.tableGame);
    if (name != null && mounted) {
      _add(TableOption.game(name));
    }
  }

  void _add(TableOption option) {
    if (_options.any((other) => other.isSameAs(option))) {
      _show(AppText.tableVoteAlreadyThere);
    } else {
      setState(() {
        _options.add(option);
        if (widget.kind == TableVoteKind.date) {
          _options.sort((option, other) => option.startsAt!.compareTo(other.startsAt!));
        }
      });
    }
  }

  void _show(String message) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));

  Future<void> _save() async {
    if (_options.length < _minOptions) {
      _show(AppText.tableVoteNeedsTwo);
      return;
    }

    final isSaved = await run(() async {
      // A player may have proposed something in the meantime
      await widget.store.loadCommunity(widget.table.communityId);
      final proposals = widget.store
              .table(widget.table.id)
              ?.optionsFor(widget.kind)
              .where((option) =>
                  option.proposedBy != null &&
                  !_knownIds.contains(option.id) &&
                  !_options.any((other) => other.isSameAs(option))) ??
          const <TableOption>[];
      await widget.store.setTableOptions(
        widget.table,
        widget.kind,
        [..._options, ...proposals].take(_maxOptions).toList(),
      );
    });
    if (isSaved && mounted) {
      Navigator.pop(context);
    }
  }
}
