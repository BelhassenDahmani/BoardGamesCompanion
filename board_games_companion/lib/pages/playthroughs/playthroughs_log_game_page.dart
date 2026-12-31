import 'dart:math';

import 'package:board_games_companion/models/hive/playthrough_note.dart';
import 'package:board_games_companion/pages/playthroughs/playthrough_notes_state.dart';
import 'package:flutter/material.dart';
import 'package:flutter_mobx/flutter_mobx.dart';
import 'package:mobx/mobx.dart';
import 'package:sliver_tools/sliver_tools.dart';

import '../../common/app_colors.dart';
import '../../common/app_icons.dart';
import '../../common/app_language.dart';
import '../../common/app_styles.dart';
import '../../common/app_text.dart';
import '../../common/app_theme.dart';
import '../../common/constants.dart';
import '../../common/dimensions.dart';
import '../../common/enums/game_family.dart';
import '../../extensions/date_time_extensions.dart';
import '../../injectable.dart';
import '../../mixins/enter_score_sheet.dart';
import '../../models/hive/board_game_details.dart';
import '../../models/hive/no_score_game_result.dart';
import '../../models/hive/player.dart';
import '../../models/navigation/edit_playthrough_page_arguments.dart';
import '../../models/navigation/player_page_arguments.dart';
import '../../models/navigation/playthough_note_page_arguments.dart';
import '../../models/navigation/playthroughs_page_arguments.dart';
import '../../models/player_score.dart';
import '../../models/playthroughs/playthrough_players_selection_result.dart';
import '../../services/expansions_service.dart';
import '../../stores/board_games_store.dart';
import '../../stores/community_plays_store.dart';
import '../../stores/player_extras_store.dart';
import '../../widgets/common/app_icon.dart';
import '../../widgets/common/elevated_icon_button.dart';
import '../../widgets/common/empty_page_information_panel.dart';
import '../../widgets/common/segmented_buttons/bgc_segmented_button.dart';
import '../../widgets/common/segmented_buttons/bgc_segmented_buttons_container.dart';
import '../../widgets/common/slivers/bgc_sliver_title_header_delegate.dart';
import '../../widgets/common/text/item_property_value_widget.dart';
import '../../widgets/player/player_avatar.dart';
import '../../widgets/player_statistics/play_stats_filter_bar.dart';
import '../../widgets/playthrough/calendar_card.dart';
import '../../widgets/playthrough/cooperative_game_result_segmented_button.dart';
import '../../widgets/playthrough/duration_dialog.dart';
import '../../widgets/playthrough/expansions_sheet.dart';
import '../../widgets/playthrough/first_player_row.dart';
import '../../widgets/playthrough/playthrough_note_list_item.dart';
import '../edit_playthrough/edit_playthrough_page.dart';
import '../edit_playthrough/playthrough_note_page.dart';
import '../enter_score/enter_score_view_model.dart';
import '../expansions/expansion_actions.dart';
import '../player/player_page.dart';
import 'log_game_table.dart';
import 'playthrough_players_selection_page.dart';
import 'playthrough_timeline.dart';
import 'playthroughs_log_game_view_model.dart';
import 'playthroughs_page.dart';

class PlaythroughsLogGamePage extends StatefulWidget {
  const PlaythroughsLogGamePage({
    required this.parentPageTabController,
    this.initialExpansionIds = const {},
    this.initialPlayers = const [],
    super.key,
  });

  final TabController parentPageTabController;
  final Set<String> initialExpansionIds;
  final List<Player> initialPlayers;

  @override
  PlaythroughsLogGamePageState createState() => PlaythroughsLogGamePageState();
}

class PlaythroughsLogGamePageState extends State<PlaythroughsLogGamePage> {
  static const double _submitButtonHeight = 48;

  late PlaythroughsLogGameViewModel viewModel;
  late Set<String> _expansionIds = widget.initialExpansionIds;
  String? _firstPlayerId;

  final ExpansionsService _expansionsService = getIt<ExpansionsService>();

  @override
  void initState() {
    super.initState();
    viewModel = getIt<PlaythroughsLogGameViewModel>();
    viewModel.loadPlayers();
    if (widget.initialPlayers.isNotEmpty) {
      viewModel.futureLoadPlayers!
          .then((_) => viewModel.setSelectedPlayers([...widget.initialPlayers]));
    } else {
      _takePlayersFromTable();
    }
  }

  /// Whoever has a table for this game right now doesn't have to pick everybody again.
  Future<void> _takePlayersFromTable() async {
    if (!getIt.isRegistered<CommunityPlaysStore>()) {
      return;
    }

    final playsStore = getIt<CommunityPlaysStore>();
    final boardGame = getIt<BoardGamesStore>().allBoardGamesMap[viewModel.boardGameId];
    final table = boardGame == null ? null : playsStore.tableNow(boardGame);
    if (table == null) {
      return;
    }

    final players = await playsStore.playersAt(table);
    // Some of them may be new
    viewModel.loadPlayers();
    await viewModel.futureLoadPlayers;
    if (mounted && _selectedPlayers.isEmpty) {
      viewModel.setSelectedPlayers(players);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Observer(
      builder: (_) {
        switch (viewModel.futureLoadPlayers?.status ?? FutureStatus.pending) {
          case FutureStatus.pending:
          case FutureStatus.rejected:
            return const SizedBox.shrink();
          case FutureStatus.fulfilled:
            return Column(
              children: [
                Expanded(child: CustomScrollView(slivers: _slivers())),
                Observer(builder: (_) => _submitButton()),
              ],
            );
        }
      },
    );
  }

  List<Player> get _selectedPlayers => viewModel.playersState.maybeWhen(
        playersSelected: (players, _) => players,
        orElse: () => const [],
      );

  List<Widget> _slivers() => [
        SliverToBoxAdapter(
          child: ExpansionNotice(
            boardGame: getIt<BoardGamesStore>().allBoardGamesMap[viewModel.boardGameId],
            expansionsService: _expansionsService,
            onChanged: (boardGame) => _reopen(boardGame),
          ),
        ),
        SliverToBoxAdapter(
          child: Observer(
            builder: (_) => LogGameTable(
              boardGame: getIt<BoardGamesStore>().allBoardGamesMap[viewModel.boardGameId],
              players: _selectedPlayers,
              myPlayerId: getIt<PlayerExtrasStore>().myPlayerId,
              onPickPlayers: () => _pickPlayers(),
              onCreatePlayer: () => _handleCreatePlayer(),
              numberOfExpansions: _expansionIds.length,
              onPickExpansions: _expansionsService.expansionsOf(viewModel.boardGameId).isEmpty
                  ? null
                  : () => _pickExpansions(),
            ),
          ),
        ),
        SliverToBoxAdapter(
          child: Observer(
            builder: (_) => _selectedPlayers.length < 2
                ? const SizedBox.shrink()
                : FirstPlayerRow(
                    players: _selectedPlayers,
                    firstPlayerId: _firstPlayerId,
                    onChanged: (playerId) => setState(() => _firstPlayerId = playerId),
                  ),
          ),
        ),
        SliverToBoxAdapter(
          child: Observer(
            builder: (_) => _TimelineSection(
              playthroughTimeline: viewModel.playthroughTimeline,
              onPlaythroughTimelineChanged: (playthroughTimeline) =>
                  viewModel.setPlaythroughTimeline(playthroughTimeline),
            ),
          ),
        ),
        Observer(
          builder: (_) => viewModel.playthroughTimeline.when(
            now: () => const SliverToBoxAdapter(child: SizedBox.shrink()),
            inThePast: () => MultiSliver(children: _oldPlay()),
          ),
        ),
        Observer(
          builder: (_) => viewModel.playersState.maybeWhen(
            noPlayers: () => const SliverToBoxAdapter(child: _NoPlayers()),
            orElse: () => const SliverToBoxAdapter(child: SizedBox.shrink()),
          ),
        ),
      ];

  List<Widget> _oldPlay() => [
        _DateAndDurationSection(
          playthroughDate: viewModel.playthroughDate,
          playthroughDuration: viewModel.playthroughDuration,
          onPlaythroughTimeChanged: (playthoughDate) => viewModel.playthroughDate = playthoughDate,
          onPlaythroughDurationChanged: (playthoughDuration) =>
              viewModel.playthroughDuration = playthoughDuration,
        ),
        if (viewModel.gameFamily == GameFamily.Cooperative)
          _CooperativeResultSection(
            cooperativeGameResult: viewModel.cooperativeGameResult,
            onCooperativeGameResultChanged: (cooperativeGameResult) =>
                viewModel.updateCooperativeGameResult(cooperativeGameResult),
          ),
        viewModel.playersState.maybeWhen(
          playersSelected: (players, playerScores) => _SelectedPlayersList(
            selectedPlayers: players,
            selectedPlayerScores: playerScores,
            onPlayerScoreUpdated: (playerScore, score) =>
                _handlePlayerScoreUpdate(playerScore, score),
            gameFamily: viewModel.gameFamily,
          ),
          orElse: () => const SliverToBoxAdapter(child: SizedBox.shrink()),
        ),
        _NotesSection(
          noteState: viewModel.notesState,
          onCreateNote: () => _createNote(),
          onDeleteNote: (note) => viewModel.deleteNote(note),
          onEditNote: (note) => _editNote(note),
        ),
      ];

  /// Without players, the first step is to pick them.
  Widget _submitButton() {
    final hasPlayers = _selectedPlayers.isNotEmpty;
    return Padding(
      padding: const EdgeInsets.all(Dimensions.standardSpacing),
      child: SizedBox(
        width: double.infinity,
        height: _submitButtonHeight,
        child: ElevatedIconButton(
          title: !hasPlayers
              ? AppText.logGamePickPlayers
              : viewModel.playthroughTimeline.when(
                  now: () => AppText.logGameStart,
                  inThePast: () => AppText.playthroughsLogGameSubmitButtonText,
                ),
          icon: AppIcon(
            hasPlayers ? AppIcons.play : AppIcons.players,
            color: AppColors.onAccentColor,
          ),
          onPressed: () => hasPlayers ? _handleLoggingPlaythrough() : _pickPlayers(),
        ),
      ),
    );
  }

  Future<void> _pickPlayers() => viewModel.players.isEmpty
      ? _handleCreatePlayer()
      : _handleSelectPlayers();

  Future<void> _pickExpansions() => showExpansionsSheet(
        context,
        baseGameId: viewModel.boardGameId,
        expansionsService: _expansionsService,
        selectedIds: _expansionIds,
        onChanged: (expansionIds) => setState(() => _expansionIds = expansionIds),
      );

  /// Opens the base game once the expansion has no plays of its own anymore.
  void _reopen(BoardGameDetails boardGame) => Navigator.pushReplacementNamed(
        context,
        PlaythroughsPage.pageRoute,
        arguments: PlaythroughsPageArguments(
          boardGameDetails: boardGame,
          boardGameImageHeroId: boardGame.id,
        ),
      );

  /// Whoever is new sits down next to the others.
  Future<void> _handleCreatePlayer() async {
    final knownIds = viewModel.players.map((player) => player.id).toSet();
    await Navigator.pushNamed(
      context,
      PlayerPage.pageRoute,
      arguments: const PlayerPageArguments(),
    );

    // MK Reload players after getting back from players page
    viewModel.loadPlayers();
    await viewModel.futureLoadPlayers;
    final newPlayers = viewModel.players.where((player) => !knownIds.contains(player.id)).toList();
    if (mounted && newPlayers.isNotEmpty) {
      viewModel.setSelectedPlayers([..._selectedPlayers, ...newPlayers]);
    }
  }

  Future<void> _handleSelectPlayers() async {
    final playersSearchResult = await Navigator.pushNamed<PlaythroughPlayersSelectionResult?>(
      context,
      PlahtyroughPlayersSelectionPage.pageRoute,
      arguments: _selectedPlayers,
    );

    playersSearchResult?.when(
      selectedPlayers: (players) => viewModel.setSelectedPlayers(players),
    );
  }

  void _handlePlayerScoreUpdate(PlayerScore playerScore, double score) {
    viewModel.updatePlayerScore(playerScore, score);
  }

  Future<void> _handleLoggingPlaythrough() async {
    final scaffoldMessengerState = ScaffoldMessenger.of(context);
    final navigatorState = Navigator.of(context);
    // Creating the play empties the table
    final firstPlayerId = _selectedPlayers.any((player) => player.id == _firstPlayerId)
        ? _firstPlayerId
        : null;
    final newPlaythrough = await viewModel.createPlaythrough();
    if (newPlaythrough == null) {
      _showLogGameFailureSnackbar(scaffoldMessengerState);
      return;
    }

    if (firstPlayerId != null) {
      await getIt<PlayerExtrasStore>().setFirstPlayerId(newPlaythrough.id, firstPlayerId);
    }
    if (mounted) {
      setState(() => _firstPlayerId = null);
    }

    if (_expansionIds.isNotEmpty) {
      await _expansionsService.setExpansionIds(newPlaythrough.id, _expansionIds);
      if (mounted) {
        setState(() => _expansionIds = widget.initialExpansionIds);
      }
    }

    viewModel.playthroughTimeline.maybeWhen(
      now: () async {
        await navigatorState.pushNamed(
          EditPlaythroughPage.pageRoute,
          arguments: EditPlaythroughPageArguments(
            playthroughId: newPlaythrough.id,
            boardGameId: viewModel.boardGameId,
            goBackPageRoute: PlaythroughsPage.pageRoute,
          ),
        );
        widget.parentPageTabController.animateTo(PlaythroughsPage.historyTabIndex);
      },
      inThePast: () => _showLogGameConfirmationSnackbar(scaffoldMessengerState),
      orElse: () {},
    );
  }

  void _showLogGameFailureSnackbar(ScaffoldMessengerState scaffoldMessengerState) {
    scaffoldMessengerState.hideCurrentSnackBar();
    scaffoldMessengerState.showSnackBar(
      SnackBar(
        margin: Dimensions.snackbarMargin,
        behavior: SnackBarBehavior.floating,
        content: Text(AppText.logGameFailureSnackbarText),
        duration: const Duration(seconds: 10),
        action: SnackBarAction(
          label: AppText.ok,
          onPressed: () => scaffoldMessengerState.hideCurrentSnackBar(),
        ),
      ),
    );
  }

  void _showLogGameConfirmationSnackbar(ScaffoldMessengerState scaffoldMessengerState) {
    scaffoldMessengerState.hideCurrentSnackBar();
    scaffoldMessengerState.showSnackBar(
      SnackBar(
        margin: Dimensions.snackbarMargin,
        behavior: SnackBarBehavior.floating,
        content: Text(AppText.logGameSuccessConfirmationSnackbarText),
        action: SnackBarAction(
          label: AppText.ok,
          onPressed: () => scaffoldMessengerState.hideCurrentSnackBar(),
        ),
      ),
    );
  }

  Future<void> _createNote() async {
    final PlaythroughNote? addedNote = await Navigator.of(context).pushNamed(
      PlaythroughNotePage.pageRoute,
      arguments: const PlaythroughNotePageArguments(),
    );

    if (addedNote == null) {
      return;
    }

    viewModel.addNote(addedNote);
  }

  Future<void> _editNote(PlaythroughNote note) async {
    final PlaythroughNote? editedNote = await Navigator.of(context).pushNamed(
      PlaythroughNotePage.pageRoute,
      arguments: PlaythroughNotePageArguments(note: note),
    );

    if (editedNote == null) {
      return;
    }

    viewModel.editNote(editedNote);
  }
}

class _TimelineSection extends StatelessWidget {
  const _TimelineSection({
    required this.playthroughTimeline,
    required this.onPlaythroughTimelineChanged,
  });

  static const double _width = 240;

  final PlaythroughTimeline playthroughTimeline;
  final void Function(PlaythroughTimeline) onPlaythroughTimelineChanged;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.all(Dimensions.doubleStandardSpacing),
        child: Center(
          child: BgcSegmentedButtonsContainer(
            width: _width,
            height: Dimensions.defaultSegmentedButtonsContainerHeight,
            child: Row(
              children: [
                for (final timeline in const [
                  PlaythroughTimeline.now(),
                  PlaythroughTimeline.inThePast(),
                ])
                  _PlaythroughTimelineSegmentedButton.chronology(
                    isSelected: playthroughTimeline == timeline,
                    playthroughTimeline: timeline,
                    onSelected: (timeline) => onPlaythroughTimelineChanged(timeline),
                  ),
              ],
            ),
          ),
        ),
      );
}

class _DateAndDurationSection extends StatelessWidget {
  const _DateAndDurationSection({
    required this.playthroughDate,
    required this.playthroughDuration,
    required this.onPlaythroughTimeChanged,
    required this.onPlaythroughDurationChanged,
  });

  final DateTime playthroughDate;
  final Duration playthroughDuration;
  final Function(DateTime) onPlaythroughTimeChanged;
  final Function(Duration) onPlaythroughDurationChanged;

  @override
  Widget build(BuildContext context) => SliverToBoxAdapter(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: Dimensions.standardSpacing),
          child: Row(
            children: [
              Expanded(
                child: _SelectPlaythroughDate(
                  playthroughDate: playthroughDate,
                  onPlaythroughTimeChanged: (playthroughDate) =>
                      onPlaythroughTimeChanged(playthroughDate),
                ),
              ),
              InkWell(
                onTap: () async {
                  final duration = await pickDuration(context, playthroughDuration);
                  if (duration != null) {
                    onPlaythroughDurationChanged(duration);
                  }
                },
                child: StatsFilterChip(
                  label: playthroughDuration == Duration.zero
                      ? AppText.logGameSetDuration
                      : formatPlayDuration(playthroughDuration),
                  icon: AppIcons.duration,
                  isActive: playthroughDuration > Duration.zero,
                ),
              ),
            ],
          ),
        ),
      );
}

class _NotesSection extends StatelessWidget {
  const _NotesSection({
    required this.noteState,
    required this.onCreateNote,
    required this.onEditNote,
    required this.onDeleteNote,
  });

  final PlaythroughNotesState noteState;
  final VoidCallback onCreateNote;
  final void Function(PlaythroughNote) onEditNote;
  final void Function(PlaythroughNote) onDeleteNote;

  @override
  Widget build(BuildContext context) {
    return MultiSliver(
      children: [
        SliverPersistentHeader(
          delegate: BgcSliverTitleHeaderDelegate.action(
            primaryTitle: AppText.playthroughsLogNotesSectionTitle,
            action: IconButton(
              icon: const AppIcon(AppIcons.add),
              onPressed: () => onCreateNote(),
            ),
          ),
        ),
        noteState.when(
          notes: (notes) => SliverPadding(
            padding: const EdgeInsets.symmetric(vertical: Dimensions.standardSpacing),
            sliver: SliverList(
              delegate: SliverChildBuilderDelegate(
                (_, index) {
                  final note = notes[index];
                  return PlaythroughNoteListItem(
                    note: note,
                    onTap: onEditNote,
                    onDelete: onDeleteNote,
                  );
                },
                childCount: notes.length,
              ),
            ),
          ),
          empty: () => Padding(
            padding: EdgeInsets.all(Dimensions.standardSpacing),
            child: Text(
              AppText.editPlaythroughNoNotesText,
              style: AppTheme.defaultTextFieldStyle,
            ),
          ),
        ),
      ],
    );
  }
}

class _CooperativeResultSection extends StatelessWidget {
  const _CooperativeResultSection({
    required this.cooperativeGameResult,
    required this.onCooperativeGameResultChanged,
  });

  final CooperativeGameResult? cooperativeGameResult;
  final void Function(CooperativeGameResult) onCooperativeGameResultChanged;

  @override
  Widget build(BuildContext context) {
    return MultiSliver(
      children: [
        SliverPersistentHeader(
          delegate: BgcSliverTitleHeaderDelegate.title(
            primaryTitle: AppText.playthroughsLogCooperativeResultSectionTitle,
          ),
        ),
        SliverPadding(
          padding: const EdgeInsets.all(Dimensions.standardSpacing),
          sliver: SliverToBoxAdapter(
            child: Row(
              children: [
                Text(
                  AppText.editPlaythroughNoScoreResultText,
                  style: AppTheme.defaultTextFieldStyle,
                ),
                const Spacer(),
                CooperativeGameResultSegmentedButton(
                  cooperativeGameResult: cooperativeGameResult,
                  onCooperativeGameResultChanged: (cooperativeGameResult) =>
                      onCooperativeGameResultChanged(cooperativeGameResult),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _PlaythroughTimelineSegmentedButton extends BgcSegmentedButton<PlaythroughTimeline> {
  _PlaythroughTimelineSegmentedButton.chronology({
    required super.isSelected,
    required PlaythroughTimeline playthroughTimeline,
    required Function(PlaythroughTimeline) onSelected,
  }) : super(
          value: playthroughTimeline,
          onTapped: (_) => onSelected(playthroughTimeline),
          child: Center(
            child: Text(
              playthroughTimeline.toFormattedText(),
              style: AppTheme.theme.textTheme.headlineMedium?.copyWith(
                color: isSelected ? AppColors.defaultTextColor : AppColors.secondaryTextColor,
              ),
            ),
          ),
        );
}

class _SelectPlaythroughDate extends StatefulWidget {
  const _SelectPlaythroughDate({
    required this.playthroughDate,
    required this.onPlaythroughTimeChanged,
  });

  final DateTime playthroughDate;
  final Function(DateTime) onPlaythroughTimeChanged;

  @override
  _SelectPlaythroughDateState createState() => _SelectPlaythroughDateState();
}

class _SelectPlaythroughDateState extends State<_SelectPlaythroughDate> {
  DateTime? _playthroughDate;

  @override
  void initState() {
    _playthroughDate = widget.playthroughDate;
    super.initState();
  }

  @override
  Widget build(BuildContext context) {
    return Row(
      children: <Widget>[
        Material(
          child: InkWell(
            onTap: () => _pickPlaythroughDate(context, _playthroughDate!),
            child: CalendarCard(_playthroughDate),
          ),
        ),
        const SizedBox(
          width: Dimensions.standardSpacing,
        ),
        Flexible(child: ItemPropertyValue(_playthroughDate.toDaysAgo())),
      ],
    );
  }

  Future<void> _pickPlaythroughDate(BuildContext context, DateTime playthroughDate) async {
    final DateTime? newPlaythroughDate = await showDatePicker(
      context: context,
      initialDate: playthroughDate,
      firstDate: playthroughDate.add(const Duration(days: -Constants.daysInTenYears)),
      lastDate: DateTime.now(),
      currentDate: playthroughDate,
      helpText: tr('Pick a playthrough date', 'Choisis la date de la partie'),
      builder: (_, Widget? child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: Theme.of(context).colorScheme.copyWith(
                  primary: AppColors.accentColor,
                ),
          ),
          child: child!,
        );
      },
    );

    if (newPlaythroughDate == null) {
      return;
    }

    setState(() {
      _playthroughDate = newPlaythroughDate;
      widget.onPlaythroughTimeChanged(_playthroughDate!);
    });
  }
}

class _SelectedPlayersList extends StatelessWidget with EnterScoreSheetMixin {
  const _SelectedPlayersList({
    required this.selectedPlayers,
    required this.selectedPlayerScores,
    required this.onPlayerScoreUpdated,
    required this.gameFamily,
  });

  final List<Player> selectedPlayers;
  final Map<String, PlayerScore> selectedPlayerScores;
  final void Function(PlayerScore, double) onPlayerScoreUpdated;
  final GameFamily gameFamily;

  @override
  Widget build(BuildContext context) {
    return SliverPadding(
      padding: const EdgeInsets.all(Dimensions.standardSpacing),
      sliver: SliverList(
        delegate: SliverChildBuilderDelegate(
          (_, index) {
            final int itemIndex = index ~/ 2;
            final player = selectedPlayers[itemIndex];
            if (index.isEven) {
              final playerScore = selectedPlayerScores[player.id]!;
              return _PlayerScore(
                playerScore: playerScore,
                gameFamily: gameFamily,
                onTap: () async {
                  final enterScoreViewModel = EnterScoreViewModel(playerScore);
                  await showEnterScoreSheet(context, enterScoreViewModel);
                  onPlayerScoreUpdated(playerScore, enterScoreViewModel.score);
                },
              );
            }

            return const SizedBox(height: Dimensions.standardSpacing);
          },
          childCount: max(0, selectedPlayers.length * 2 - 1),
        ),
      ),
    );
  }
}

class _NoPlayers extends StatelessWidget {
  const _NoPlayers();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: EmptyPageInformationPanel(
        title: AppText.playthroughsLogGamePageCreatePlayerTitle,
        subtitle: AppText.playthroughsLogGamePageCreatePlayerSubtitle,
        icon: AppIcon(
          AppIcons.players,
          size: Dimensions.emptyPageTitleIconSize,
          color: AppColors.accentColor,
        ),
      ),
    );
  }
}

class _PlayerScore extends StatelessWidget {
  const _PlayerScore({
    required this.playerScore,
    required this.gameFamily,
    required this.onTap,
  });

  final PlayerScore playerScore;
  final GameFamily gameFamily;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: () => onTap(),
      child: Row(
        children: <Widget>[
          SizedBox(
            height: Dimensions.smallPlayerAvatarSize.height,
            width: Dimensions.smallPlayerAvatarSize.width,
            child: PlayerAvatar(
              player: playerScore.player,
              avatarImageSize: Dimensions.smallPlayerAvatarSize,
            ),
          ),
          const SizedBox(width: Dimensions.doubleStandardSpacing),
          if (gameFamily == GameFamily.LowestScore || gameFamily == GameFamily.HighestScore)
            _PlayerScoreScoreGameFamily(playerScore: playerScore),
          if (gameFamily == GameFamily.Cooperative)
            _PlayerScoreCooperativeGameFamily(
              noScoreGameResult: playerScore.score.noScoreGameResult,
            ),
        ],
      ),
    );
  }
}

class _PlayerScoreScoreGameFamily extends StatelessWidget {
  const _PlayerScoreScoreGameFamily({
    required this.playerScore,
  });

  final PlayerScore playerScore;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: <Widget>[
        Text(
          playerScore.score.scoreFormatted ?? '-',
          style: AppStyles.playerScoreTextStyle,
        ),
        const SizedBox(height: Dimensions.halfStandardSpacing),
        Text(AppText.editPlaythroughScorePoints, style: AppTheme.theme.textTheme.bodyMedium),
      ],
    );
  }
}

class _PlayerScoreCooperativeGameFamily extends StatelessWidget {
  const _PlayerScoreCooperativeGameFamily({required this.noScoreGameResult});

  final NoScoreGameResult? noScoreGameResult;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: <Widget>[
        Text(
          noScoreGameResult.toPlayerAvatarDisplayText(),
          style: AppStyles.playerScoreTextStyle,
        ),
      ],
    );
  }
}
