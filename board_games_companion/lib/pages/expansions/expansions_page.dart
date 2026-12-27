import 'package:flutter/material.dart';
import 'package:flutter_mobx/flutter_mobx.dart';
import 'package:sprintf/sprintf.dart';

import '../../common/app_text.dart';
import '../../common/app_theme.dart';
import '../../common/dimensions.dart';
import '../../extensions/string_extensions.dart';
import '../../models/hive/board_game_details.dart';
import '../../models/navigation/create_board_game_page_arguments.dart';
import '../../models/results/board_game_creation_result.dart';
import '../../services/expansions_service.dart';
import '../../stores/board_games_store.dart';
import '../../widgets/board_games/games_sliver.dart';
import '../../widgets/common/bgc_search_field.dart';
import '../../widgets/common/page_container.dart';
import '../../widgets/player_statistics/player_statistics_row.dart';
import '../../widgets/player_statistics/statistics_card.dart';
import '../create_board_game/create_board_game_page.dart';
import 'expansion_actions.dart';

/// Shows which base game every expansion of the user belongs to.
class ExpansionsPage extends StatefulWidget {
  const ExpansionsPage({
    required this.expansionsService,
    required this.boardGamesStore,
    super.key,
  });

  static const String pageRoute = '/expansions';

  final ExpansionsService expansionsService;
  final BoardGamesStore boardGamesStore;

  @override
  State<ExpansionsPage> createState() => _ExpansionsPageState();
}

class _ExpansionsPageState extends State<ExpansionsPage> {
  final _searchController = TextEditingController();
  bool _isMoving = false;

  ExpansionsService get _service => widget.expansionsService;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          title: const Text(AppText.expansionsPageTitle, style: AppTheme.titleTextStyle),
        ),
        body: SafeArea(
          child: PageContainer(
            child: Observer(
              builder: (context) {
                final expansions = _service.myExpansions;
                final missing = <BoardGameDetails>[];
                final linked = <BoardGameDetails>[];
                final separate = <BoardGameDetails>[];
                for (final expansion in expansions) {
                  (_service.baseGameOf(expansion.id) != null
                          ? linked
                          : _service.isMissingBaseGame(expansion)
                              ? missing
                              : separate)
                      .add(expansion);
                }
                final toMove = linked.where((expansion) => _canMove(expansion)).toList();

                return CustomScrollView(
                  slivers: [
                    SliverToBoxAdapter(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Padding(
                            padding: EdgeInsets.all(Dimensions.standardSpacing),
                            child: Text(AppText.expansionsPageExplanation),
                          ),
                          StatisticsCard(
                            title: AppText.expansionsPageTitle,
                            count: expansions.length,
                            children: [
                              if (expansions.isEmpty) const Text(AppText.expansionsEmpty),
                              PlayerStatisticsRow(
                                title: AppText.expansionsAddNew,
                                onTap: () async => _addNew(context),
                              ),
                              if (toMove.isNotEmpty)
                                PlayerStatisticsRow(
                                  title: sprintf(
                                    AppText.expansionsMoveAllFormat,
                                    [formatPlays(_numberOfPlays(toMove))],
                                  ),
                                  onTap: _isMoving ? null : () async => _moveAll(context, toMove),
                                ),
                              if (_service.canUndoMerge)
                                PlayerStatisticsRow(
                                  title: AppText.expansionsUndoMove,
                                  onTap: _isMoving ? null : () async => _undo(context),
                                ),
                              PlayerStatisticsRow(
                                title: AppText.expansionsLinkAnotherGame,
                                hasSeparator: false,
                                onTap: () async => _linkAnotherGame(context),
                              ),
                            ],
                          ),
                          if (expansions.isNotEmpty)
                            BgcSearchField(
                              controller: _searchController,
                              hintText: AppText.expansionsSearchHint,
                              onChanged: (_) => setState(() {}),
                            ),
                          if (expansions.isNotEmpty)
                            const Padding(
                              padding: EdgeInsets.symmetric(
                                horizontal: Dimensions.standardSpacing,
                              ),
                              child: GamesLayoutMenu(),
                            ),
                        ],
                      ),
                    ),
                    ..._section(context, AppText.expansionsMissingBaseGame, missing),
                    ..._section(context, AppText.expansionsLinked, linked),
                    ..._section(context, AppText.expansionsSeparate, separate),
                  ],
                );
              },
            ),
          ),
        ),
      );

  List<Widget> _section(BuildContext context, String title, List<BoardGameDetails> expansions) =>
      gamesSection(title, [
        for (final expansion in expansions)
          if (matchesSearchQuery(
            '${expansion.name} ${_describe(expansion) ?? ''}',
            _searchController.text,
          ))
            GameEntry(
              id: expansion.id,
              name: expansion.name,
              imageUrl: expansion.thumbnailUrl,
              details: _describe(expansion),
              onTap: () => showExpansionOptions(context, _service, expansion),
            ),
      ]);

  String? _describe(BoardGameDetails expansion) {
    final baseGame = _service.baseGameOf(expansion.id);
    final numberOfPlays = _service.separatePlays(expansion.id).length;
    final details = [
      if (baseGame != null) sprintf(AppText.expansionsBaseGameFormat, [baseGame.name]),
      if (numberOfPlays > 0) formatPlays(numberOfPlays),
    ];
    return details.isEmpty ? null : details.join(', ');
  }

  bool _canMove(BoardGameDetails expansion) {
    final baseGame = _service.baseGameOf(expansion.id);
    return baseGame != null &&
        _service.separatePlays(expansion.id).isNotEmpty &&
        !_service.isScoredDifferently(expansion, baseGame);
  }

  int _numberOfPlays(List<BoardGameDetails> expansions) => expansions.fold(
        0,
        (total, expansion) => total + _service.separatePlays(expansion.id).length,
      );

  Future<void> _moveAll(BuildContext context, List<BoardGameDetails> expansions) async {
    final plays = formatPlays(_numberOfPlays(expansions));
    final isConfirmed = await confirmMove(
      context,
      title: AppText.expansionsMoveAllTitle,
      content: sprintf(AppText.expansionsMoveAllContentFormat, [plays]),
    );
    if (!isConfirmed || !context.mounted) {
      return;
    }

    await _run(context, AppText.expansionsMovedFormat, () async {
      var numberOfPlays = 0;
      for (final expansion in expansions) {
        numberOfPlays += await _service.mergeIntoBaseGame(expansion.id);
      }

      return numberOfPlays;
    });
  }

  Future<void> _undo(BuildContext context) =>
      _run(context, AppText.expansionsUndoneFormat, () => _service.undoMerge());

  Future<void> _run(
    BuildContext context,
    String messageFormat,
    Future<int> Function() action,
  ) async {
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _isMoving = true);
    try {
      final numberOfPlays = await action();
      messenger.showSnackBar(SnackBar(
        margin: Dimensions.snackbarMargin,
        behavior: SnackBarBehavior.floating,
        content: Text(sprintf(messageFormat, [formatPlays(numberOfPlays)])),
      ));
    } finally {
      if (mounted) {
        setState(() => _isMoving = false);
      }
    }
  }

  Future<void> _addNew(BuildContext context) async {
    final result = await Navigator.pushNamed<GameCreationResult>(
      context,
      CreateBoardGamePage.pageRoute,
      arguments: const CreateBoardGamePageArguments(),
    );
    final expansionId = result?.maybeWhen(
      saveSuccess: (boardGameId, _) => boardGameId,
      orElse: () => null,
    );
    final expansion = widget.boardGamesStore.allBoardGamesMap[expansionId];
    if (expansion == null) {
      return;
    }

    // It stays on the list of expansions without a base game if none gets picked
    await widget.boardGamesStore.addOrUpdateBoardGame(expansion.copyWith(isExpansion: true));
    if (context.mounted) {
      await pickBaseGame(context, _service, expansion);
    }
  }

  Future<void> _linkAnotherGame(BuildContext context) async {
    final expansionIds = _service.myExpansions.map((expansion) => expansion.id).toSet();
    final expansion = await pickBoardGame(
      context,
      title: AppText.expansionsPickExpansion,
      boardGames: widget.boardGamesStore.allBoardGames
          .where((game) => game.isInAnyCollection && !expansionIds.contains(game.id))
          .toList()
        ..sort((game, otherGame) =>
            game.name.toLowerCase().compareTo(otherGame.name.toLowerCase())),
    );
    if (expansion != null && context.mounted) {
      await pickBaseGame(context, _service, expansion);
    }
  }
}
