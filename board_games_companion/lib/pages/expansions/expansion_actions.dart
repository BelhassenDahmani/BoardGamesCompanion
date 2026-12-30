import 'package:flutter/material.dart';
import 'package:flutter_mobx/flutter_mobx.dart';
import 'package:sprintf/sprintf.dart';

import '../../common/app_colors.dart';
import '../../common/app_icons.dart';
import '../../common/app_text.dart';
import '../../common/app_theme.dart';
import '../../common/dimensions.dart';
import '../../models/hive/board_game_details.dart';
import '../../services/expansions_service.dart';
import '../../widgets/common/app_menu.dart';
import '../../widgets/player_statistics/player_statistics_row.dart';
import '../../widgets/player_statistics/search_selection_page.dart';
import '../../widgets/player_statistics/statistics_card.dart';

enum _ExpansionOption { pickBaseGame, keepSeparate, movePlays }

/// Lets the user decide how an expansion is linked. Returns whether anything has changed.
Future<bool> showExpansionOptions(
  BuildContext context,
  ExpansionsService expansionsService,
  BoardGameDetails expansion,
) async {
  final baseGame = expansionsService.baseGameOf(expansion.id);
  final numberOfPlays = expansionsService.separatePlays(expansion.id).length;
  final options = {
    if (baseGame != null && numberOfPlays > 0)
      _ExpansionOption.movePlays: sprintf(
        AppText.expansionsMovePlaysFormat,
        [formatPlays(numberOfPlays), baseGame.name],
      ),
    _ExpansionOption.pickBaseGame:
        baseGame == null ? AppText.expansionsPickBaseGame : AppText.expansionsChangeBaseGame,
    _ExpansionOption.keepSeparate: AppText.expansionsKeepSeparate,
  };
  final option = await showAppMenu<_ExpansionOption>(
    context,
    title: expansion.name,
    options: [
      for (final entry in options.entries)
        MenuOption(
          value: entry.key,
          title: entry.value,
          icon: switch (entry.key) {
            _ExpansionOption.movePlays => AppIcons.move,
            _ExpansionOption.pickBaseGame => AppIcons.games,
            _ExpansionOption.keepSeparate => AppIcons.expansions,
          },
        ),
    ],
  );
  if (option == null || !context.mounted) {
    return false;
  }

  switch (option) {
    case _ExpansionOption.pickBaseGame:
      return pickBaseGame(context, expansionsService, expansion);
    case _ExpansionOption.keepSeparate:
      await expansionsService.keepSeparate(expansion.id);
      return true;
    case _ExpansionOption.movePlays:
      return movePlaysToBaseGame(context, expansionsService, expansion);
  }
}

/// Returns whether a base game was picked.
Future<bool> pickBaseGame(
  BuildContext context,
  ExpansionsService expansionsService,
  BoardGameDetails expansion,
) async {
  final baseGame = await pickBoardGame(
    context,
    title: AppText.expansionsPickBaseGame,
    boardGames: expansionsService.possibleBaseGames(expansion),
  );
  if (baseGame == null) {
    return false;
  }

  await expansionsService.linkToBaseGame(expansion.id, baseGame.id);
  if (context.mounted && expansionsService.separatePlays(expansion.id).isNotEmpty) {
    await movePlaysToBaseGame(context, expansionsService, expansion);
  }

  return true;
}

Future<BoardGameDetails?> pickBoardGame(
  BuildContext context, {
  required String title,
  required List<BoardGameDetails> boardGames,
}) =>
    Navigator.push<BoardGameDetails>(
      context,
      MaterialPageRoute<BoardGameDetails>(
        settings: const RouteSettings(name: SearchSelectionPage.gamesPageRoute),
        builder: (_) => SearchSelectionPage<BoardGameDetails>(
          title: title,
          searchHint: AppText.playerGamesSearchHint,
          items: boardGames,
          nameOf: (boardGame) => boardGame.name,
          gameOf: (boardGame) => (id: boardGame.id, imageUrl: boardGame.thumbnailUrl),
        ),
      ),
    );

/// Asks before moving anything. Returns whether the plays were moved.
Future<bool> movePlaysToBaseGame(
  BuildContext context,
  ExpansionsService expansionsService,
  BoardGameDetails expansion,
) async {
  final baseGame = expansionsService.baseGameOf(expansion.id);
  if (baseGame == null) {
    return false;
  }

  if (expansionsService.isScoredDifferently(expansion, baseGame)) {
    await showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        content: Text(sprintf(
          AppText.expansionsScoredDifferentlyFormat,
          [expansion.name, baseGame.name],
        )),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text(AppText.ok, style: TextStyle(color: AppColors.accentColor)),
          ),
        ],
      ),
    );
    return false;
  }

  final isConfirmed = await confirmMove(
    context,
    title: sprintf(
      AppText.expansionsMoveTitleFormat,
      [formatPlays(expansionsService.separatePlays(expansion.id).length)],
    ),
    content: sprintf(AppText.expansionsMoveContentFormat, [baseGame.name, expansion.name]),
  );
  if (isConfirmed) {
    await expansionsService.mergeIntoBaseGame(expansion.id);
  }

  return isConfirmed;
}

Future<bool> confirmMove(
  BuildContext context, {
  required String title,
  required String content,
}) async =>
    await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: Text(content),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text(AppText.cancel, style: TextStyle(color: AppColors.accentColor)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text(
              AppText.expansionsMove,
              style: TextStyle(color: AppColors.accentColor),
            ),
          ),
        ],
      ),
    ) ??
    false;

/// Shown when the user is about to log a play on an expansion instead of on its base game.
class ExpansionNotice extends StatelessWidget {
  const ExpansionNotice({
    required this.boardGame,
    required this.expansionsService,
    required this.onChanged,
    super.key,
  });

  final BoardGameDetails? boardGame;
  final ExpansionsService expansionsService;
  final ValueChanged<BoardGameDetails> onChanged;

  @override
  Widget build(BuildContext context) => Observer(
        builder: (context) {
          final expansion = boardGame;
          final baseGame = expansion == null ? null : expansionsService.baseGameOf(expansion.id);
          if (expansion == null ||
              (baseGame == null && !expansionsService.isMissingBaseGame(expansion))) {
            return const SizedBox.shrink();
          }

          return StatisticsCard(
            title: AppText.expansionsUsed,
            children: [
              Text(baseGame == null
                  ? AppText.expansionsNoticeMissingBaseGame
                  : sprintf(AppText.expansionsNoticeFormat, [baseGame.name])),
              if (baseGame != null)
                PlayerStatisticsRow(
                  title: sprintf(AppText.expansionsMovePlaysFormat, [
                    formatPlays(expansionsService.separatePlays(expansion.id).length),
                    baseGame.name,
                  ]),
                  onTap: () async => _apply(
                    movePlaysToBaseGame(context, expansionsService, expansion),
                    expansion,
                  ),
                ),
              PlayerStatisticsRow(
                title: baseGame == null
                    ? AppText.expansionsPickBaseGame
                    : AppText.expansionsChangeBaseGame,
                onTap: () async =>
                    _apply(pickBaseGame(context, expansionsService, expansion), expansion),
              ),
              PlayerStatisticsRow(
                title: AppText.expansionsKeepSeparate,
                hasSeparator: false,
                onTap: () async => expansionsService.keepSeparate(expansion.id),
              ),
            ],
          );
        },
      );

  Future<void> _apply(Future<bool> action, BoardGameDetails expansion) async {
    if (await action) {
      onChanged(expansion);
    }
  }
}

/// Shows the base game of an expansion and lets the user change it.
class ExpansionBaseGameCard extends StatelessWidget {
  const ExpansionBaseGameCard({
    required this.boardGame,
    required this.expansionsService,
    super.key,
  });

  final BoardGameDetails boardGame;
  final ExpansionsService expansionsService;

  @override
  Widget build(BuildContext context) => Observer(
        builder: (context) {
          final baseGame = expansionsService.baseGameOf(boardGame.id);
          if (baseGame == null && !(boardGame.isExpansion ?? false)) {
            return const SizedBox.shrink();
          }

          return StatisticsCard(
            title: AppText.expansionsBaseGame,
            children: [
              PlayerStatisticsRow(
                title: baseGame?.name ??
                    (expansionsService.isMissingBaseGame(boardGame)
                        ? AppText.expansionsMissingBaseGame
                        : AppText.expansionsSeparate),
                hasSeparator: false,
                onTap: () async => showExpansionOptions(context, expansionsService, boardGame),
              ),
            ],
          );
        },
      );
}
