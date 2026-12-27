import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../common/app_text.dart';
import '../../common/app_theme.dart';
import '../../common/dimensions.dart';
import '../../models/community/community_models.dart';
import '../../stores/community_store.dart';
import '../../widgets/common/default_icon.dart';
import '../../widgets/common/elevated_icon_button.dart';
import '../../widgets/common/page_container.dart';
import '../../widgets/player_statistics/play_stats_filter_bar.dart';
import '../../widgets/player_statistics/player_statistics_row.dart';
import '../../widgets/player_statistics/search_selection_page.dart';
import '../../widgets/player_statistics/statistics_card.dart';
import 'community_widgets.dart';

class GameTableFormArguments {
  const GameTableFormArguments({required this.communityId, this.game, this.table});

  final String communityId;
  final CommunityGame? game;

  /// The table to change, null for a new one.
  final GameTable? table;
}

/// Plans a new table or changes an existing one.
class GameTableFormPage extends StatefulWidget {
  const GameTableFormPage({
    required this.store,
    required this.arguments,
    super.key,
  });

  static const String pageRoute = '/gameTableForm';

  final CommunityStore store;
  final GameTableFormArguments arguments;

  @override
  State<GameTableFormPage> createState() => _GameTableFormPageState();
}

class _GameTableFormPageState extends State<GameTableFormPage> with CommunityActions {
  static const int _minSeats = 2;
  static const int _maxSeats = 30;
  static const int _defaultSeats = 4;
  static const int _defaultHour = 16;

  static final DateFormat _dayFormat = DateFormat('EEEE d MMMM y');
  static final DateFormat _timeFormat = DateFormat('HH:mm');

  late final GameTable? _table = widget.arguments.table;
  late final _gameController =
      TextEditingController(text: _table?.gameName ?? widget.arguments.game?.name);
  late final _locationController = TextEditingController(text: _table?.location);
  late final _notesController = TextEditingController(text: _table?.notes);
  late String? _gameId = _table?.gameId ?? widget.arguments.game?.id;
  late String _pickedName = _gameController.text;
  late DateTime _startsAt = _table?.startsAt ?? _tomorrow();
  late int _seats = _table?.seats ?? _seatsFor(widget.arguments.game);
  late TableVisibility _visibility = _table?.visibility ?? TableVisibility.open;
  final Set<String> _invitedIds = {};

  static DateTime _tomorrow() {
    final now = DateTime.now();
    return DateTime(now.year, now.month, now.day + 1, _defaultHour);
  }

  int _seatsFor(CommunityGame? game) =>
      (game?.maxPlayers ?? _defaultSeats).clamp(_minSeats, _maxSeats);

  @override
  void dispose() {
    _gameController.dispose();
    _locationController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final details = widget.store.details(widget.arguments.communityId);
    final otherMembers = (details?.members ?? const <CommunityUser>[])
        .where((member) => member.id != widget.store.me?.id)
        .toList();

    return Scaffold(
      appBar: AppBar(
        title: Text(
          _table == null ? AppText.communityNewTable : AppText.tableEditTitle,
          style: AppTheme.titleTextStyle,
        ),
      ),
      body: SafeArea(
        child: PageContainer(
          child: ListView(
            children: [
              if (isBusy) const LinearProgressIndicator(),
              StatisticsCard(
                title: AppText.tableGame,
                children: [
                  CommunityTextField(controller: _gameController, label: AppText.tableGame),
                  if (details != null && details.games.isNotEmpty)
                    PlayerStatisticsRow(
                      title: AppText.tablePickGame,
                      leading: const Icon(Icons.search),
                      hasSeparator: false,
                      onTap: () => _pickGame(details.games),
                    ),
                ],
              ),
              StatisticsCard(
                title: AppText.tableTitle,
                children: [
                  PlayerStatisticsRow(
                    title: AppText.tableDate,
                    value: _dayFormat.format(_startsAt),
                    onTap: () => _pickDate(),
                  ),
                  PlayerStatisticsRow(
                    title: AppText.tableTime,
                    value: _timeFormat.format(_startsAt),
                    onTap: () => _pickTime(),
                  ),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          AppText.tableSeats,
                          style: AppTheme.theme.textTheme.bodyLarge,
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.remove),
                        onPressed:
                            _seats > _minSeats ? () => setState(() => _seats--) : null,
                      ),
                      Text('$_seats', style: AppTheme.theme.textTheme.displaySmall),
                      IconButton(
                        icon: const Icon(Icons.add),
                        onPressed:
                            _seats < _maxSeats ? () => setState(() => _seats++) : null,
                      ),
                    ],
                  ),
                  CommunityTextField(
                    controller: _locationController,
                    label: AppText.tableLocation,
                  ),
                  CommunityTextField(
                    controller: _notesController,
                    label: AppText.tableNotes,
                    maxLines: 3,
                  ),
                ],
              ),
              StatisticsCard(
                title: AppText.tableWho,
                children: [
                  for (final (visibility, title, description) in const [
                    (TableVisibility.open, AppText.tableOpen, AppText.tableOpenDescription),
                    (TableVisibility.closed, AppText.tableClosed, AppText.tableClosedDescription),
                    (TableVisibility.hidden, AppText.tableHidden, AppText.tableHiddenDescription),
                  ])
                    InkWell(
                      onTap: () => setState(() => _visibility = visibility),
                      child: PlayerStatisticsRow(
                        leading: Icon(
                          _visibility == visibility
                              ? Icons.radio_button_checked
                              : Icons.radio_button_unchecked,
                        ),
                        title: title,
                        subtitle: description,
                      ),
                    ),
                ],
              ),
              if (_table == null && otherMembers.isNotEmpty)
                StatisticsCard(
                  title: AppText.tableInvite,
                  count: _invitedIds.length,
                  children: [
                    Wrap(
                      spacing: Dimensions.standardSpacing,
                      runSpacing: Dimensions.standardSpacing,
                      children: [
                        for (final member in otherMembers)
                          CommunityToggle(
                            label: member.username,
                            isActive: _invitedIds.contains(member.id),
                            onChanged: (isInvited) => setState(
                              () => isInvited
                                  ? _invitedIds.add(member.id)
                                  : _invitedIds.remove(member.id),
                            ),
                          ),
                        if (otherMembers.length > 1)
                          InkWell(
                            onTap: () => setState(
                              () => _invitedIds.addAll(otherMembers.map((member) => member.id)),
                            ),
                            child: const StatsFilterChip(
                              label: AppText.reviewEveryone,
                              icon: Icons.group,
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              Padding(
                padding: const EdgeInsets.all(Dimensions.doubleStandardSpacing),
                child: Center(
                  child: ElevatedIconButton(
                    title: AppText.communitySave,
                    icon: const DefaultIcon(Icons.check),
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

  Future<void> _pickGame(List<CommunityGame> games) async {
    final game = await Navigator.push<CommunityGame>(
      context,
      MaterialPageRoute<CommunityGame>(
        settings: const RouteSettings(name: SearchSelectionPage.gamesPageRoute),
        builder: (_) => SearchSelectionPage<CommunityGame>(
          title: AppText.tablePickGame,
          searchHint: AppText.playerGamesSearchHint,
          items: games.where((game) => !game.isExpansion).toList(),
          nameOf: (game) => game.name,
          detailsOf: (game) => game.owners.map((owner) => owner.username).join(', '),
          gameOf: (game) => (id: game.id, imageUrl: game.imageUrl),
        ),
      ),
    );
    if (game != null && mounted) {
      setState(() {
        _gameController.text = game.name;
        _pickedName = game.name;
        _gameId = game.id;
        if (_table == null) {
          _seats = _seatsFor(game);
        }
      });
    }
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final date = await showDatePicker(
      context: context,
      initialDate: _startsAt.isBefore(now) ? now : _startsAt,
      firstDate: now,
      lastDate: DateTime(now.year + 1, now.month, now.day),
    );
    if (date != null && mounted) {
      setState(() => _startsAt =
          DateTime(date.year, date.month, date.day, _startsAt.hour, _startsAt.minute));
    }
  }

  Future<void> _pickTime() async {
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_startsAt),
    );
    if (time != null && mounted) {
      setState(() => _startsAt = DateTime(
          _startsAt.year, _startsAt.month, _startsAt.day, time.hour, time.minute));
    }
  }

  Future<void> _save() async {
    final gameName = _gameController.text.trim();
    final error = gameName.isEmpty
        ? AppText.tableNeedsGame
        : _startsAt.isBefore(DateTime.now()) && _startsAt != _table?.startsAt
            ? AppText.tableNeedsFuture
            : null;
    if (error != null) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(error)));
      return;
    }

    final isSaved = await run(() => widget.store.saveTable(
          tableId: _table?.id,
          communityId: widget.arguments.communityId,
          // A typed name is another game than the picked one
          gameId: gameName == _pickedName ? _gameId : null,
          gameName: gameName,
          startsAt: _startsAt,
          location: _locationController.text.trim(),
          notes: _notesController.text.trim(),
          seats: _seats,
          visibility: _visibility,
          invitedIds: _invitedIds,
        ));
    if (isSaved && mounted) {
      Navigator.pop(context);
    }
  }
}
