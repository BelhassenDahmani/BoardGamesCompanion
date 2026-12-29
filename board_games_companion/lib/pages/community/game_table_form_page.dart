import 'dart:math';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:sprintf/sprintf.dart';

import '../../common/app_icons.dart';
import '../../common/app_text.dart';
import '../../common/app_theme.dart';
import '../../common/dimensions.dart';
import '../../models/community/community_models.dart';
import '../../stores/community_store.dart';
import '../../stores/game_owners_store.dart';
import '../../utilities/seats_calculator.dart';
import '../../widgets/common/app_icon.dart';
import '../../widgets/common/default_icon.dart';
import '../../widgets/common/elevated_icon_button.dart';
import '../../widgets/common/page_container.dart';
import '../../widgets/player_statistics/play_stats_filter_bar.dart';
import '../../widgets/player_statistics/player_statistics_row.dart';
import '../../widgets/player_statistics/statistics_card.dart';
import 'community_widgets.dart';
import 'seats_view.dart';
import 'table_owners_row.dart';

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
    this.ownersStore,
    super.key,
  });

  static const String pageRoute = '/gameTableForm';

  final CommunityStore store;
  final GameTableFormArguments arguments;
  final GameOwnersStore? ownersStore;

  @override
  State<GameTableFormPage> createState() => _GameTableFormPageState();
}

class _GameTableFormPageState extends State<GameTableFormPage> with CommunityActions {
  static const int _minSeats = 2;
  static const int _maxSeats = 30;
  static const int _defaultSeats = 4;
  static const int _defaultHour = 16;
  static const Size _seatsSize = Size(220, 170);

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
  late int _pickedSeats = _table?.seats ?? _seatsFor(widget.arguments.game);
  int? _pickedMaxPlayers;
  late TableVisibility _visibility = _table?.visibility ?? TableVisibility.open;
  final Set<String> _invitedIds = {};

  static DateTime _tomorrow() {
    final now = DateTime.now();
    return DateTime(now.year, now.month, now.day + 1, _defaultHour);
  }

  static int _seatsFor(CommunityGame? game) =>
      ((game?.hasMaxPlayers ?? false) ? game!.maxPlayers! : _defaultSeats)
          .clamp(_minSeats, _maxSeats);

  List<CommunityGame> get _games =>
      widget.store.details(widget.arguments.communityId)?.games ?? const [];

  CommunityGame? get _game => findCommunityGame(_gameController.text, _games);

  SeatLimit? get _knownLimit {
    final game = _game;
    return game == null ? null : calculateSeatLimit(game, _games);
  }

  /// Set by hand when nobody knows how many players the game is for.
  int get _ownMaxPlayers => _pickedMaxPlayers ?? max(_table?.seats ?? 0, _defaultSeats);

  int get _maxPlayers =>
      (_knownLimit?.seats ?? _ownMaxPlayers).clamp(_minSeats, _maxSeats);

  int get _seats => min(_pickedSeats, _maxPlayers);

  @override
  void initState() {
    super.initState();
    _gameController.addListener(_updateLimit);
  }

  /// Another name may be another game, with another number of players.
  void _updateLimit() => setState(() {});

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
                      leading: const AppIcon(AppIcons.search),
                      hasSeparator: false,
                      onTap: () => _pickGame(details.games),
                    ),
                  if (widget.ownersStore != null && _gameController.text.trim().isNotEmpty)
                    TableOwnersRow(
                      ownersStore: widget.ownersStore!,
                      communityId: widget.arguments.communityId,
                      gameName: _gameController.text,
                      gameId: _gameController.text.trim() == _pickedName ? _gameId : null,
                      players: [
                        ...?_table?.withStatus(TablePlayerStatus.joined),
                        if (_table == null && widget.store.me != null) widget.store.me!,
                        ...otherMembers.where((member) => _invitedIds.contains(member.id)),
                      ],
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
                  if (_knownLimit == null)
                    _Stepper(
                      title: AppText.tableMaxPlayers,
                      subtitle: AppText.tableMaxPlayersHint,
                      value: _ownMaxPlayers,
                      min: _minSeats,
                      max: _maxSeats,
                      onChanged: (value) => setState(() => _pickedMaxPlayers = value),
                    ),
                  _Stepper(
                    title: AppText.tableSeats,
                    subtitle: _describeLimit(),
                    value: _seats,
                    min: _minSeats,
                    max: _maxPlayers,
                    onChanged: (value) => setState(() => _pickedSeats = value),
                  ),
                  Center(
                    child: SeatsView(
                      size: _seatsSize,
                      seats: _seats,
                      players: _table?.withStatus(TablePlayerStatus.joined) ??
                          [if (widget.store.me != null) widget.store.me!],
                      hostId: widget.store.me?.id,
                      myId: widget.store.me?.id,
                      gameId: _game?.id ?? '',
                      imageUrl: _game?.imageUrl,
                    ),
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
                        leading: AppIcon(
                          _visibility == visibility
                              ? AppIcons.picked
                              : AppIcons.notPicked,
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
                            label: member.name,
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
                              icon: AppIcons.allPlayers,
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

  String _describeLimit() {
    final expansion = _knownLimit?.expansion;
    return expansion == null
        ? sprintf(AppText.tableMaxPlayersFormat, [_maxPlayers])
        : sprintf(AppText.tableMaxPlayersExpansionFormat, [
            _maxPlayers,
            expansion.name,
            expansion.owners.map((owner) => owner.name).join(', '),
          ]);
  }

  Future<void> _pickGame(List<CommunityGame> games) async {
    final game = await pickCommunityGame(context, games);
    if (game != null && mounted) {
      setState(() {
        _gameController.text = game.name;
        _pickedName = game.name;
        _gameId = game.id;
        if (_table == null) {
          _pickedSeats = _seatsFor(game);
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

    final game = _game;
    final maxPlayers = _pickedMaxPlayers;
    final isSaved = await run(() async {
      if (game != null && maxPlayers != null && _knownLimit == null) {
        await widget.store.setMaxPlayers(game, maxPlayers);
      }
      await widget.store.saveTable(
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
      );
    });
    if (isSaved && mounted) {
      Navigator.pop(context);
    }
  }
}

class _Stepper extends StatelessWidget {
  const _Stepper({
    required this.title,
    required this.subtitle,
    required this.value,
    required this.min,
    required this.max,
    required this.onChanged,
  });

  final String title;
  final String subtitle;
  final int value;
  final int min;
  final int max;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) => Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: AppTheme.theme.textTheme.bodyLarge),
                Text(subtitle, style: AppTheme.theme.textTheme.titleMedium),
              ],
            ),
          ),
          IconButton(
            icon: const AppIcon(AppIcons.remove),
            tooltip: '$title -',
            onPressed: value > min ? () => onChanged(value - 1) : null,
          ),
          Text('$value', style: AppTheme.theme.textTheme.displaySmall),
          IconButton(
            icon: const AppIcon(AppIcons.add),
            tooltip: '$title +',
            onPressed: value < max ? () => onChanged(value + 1) : null,
          ),
        ],
      );
}
