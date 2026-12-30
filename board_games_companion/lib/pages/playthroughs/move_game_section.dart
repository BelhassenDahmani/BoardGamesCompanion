import 'package:flutter/material.dart';
import 'package:flutter_mobx/flutter_mobx.dart';
import 'package:sprintf/sprintf.dart';

import '../../common/app_colors.dart';
import '../../common/app_icons.dart';
import '../../common/app_text.dart';
import '../../common/app_theme.dart';
import '../../models/hive/board_game_details.dart';
import '../../services/expansions_service.dart';
import '../../stores/board_games_store.dart';
import '../../stores/playthroughs_store.dart';
import '../../widgets/common/app_icon.dart';
import '../../widgets/common/app_menu.dart';
import '../../widgets/player_statistics/play_stats_filter_bar.dart';
import '../../widgets/player_statistics/player_statistics_row.dart';
import '../community/community_widgets.dart';
import 'pick_game_page.dart';

/// Moves the history of a game to another edition of it.
class MoveGameSection extends StatefulWidget {
  const MoveGameSection({
    required this.boardGameId,
    required this.boardGamesStore,
    required this.playthroughsStore,
    required this.expansionsService,
    super.key,
  });

  final String boardGameId;
  final BoardGamesStore boardGamesStore;
  final PlaythroughsStore playthroughsStore;
  final ExpansionsService expansionsService;

  @override
  State<MoveGameSection> createState() => _MoveGameSectionState();
}

class _MoveGameSectionState extends State<MoveGameSection> with CommunityActions {
  @override
  Widget build(BuildContext context) => Observer(
        builder: (_) => PlayerStatisticsRow(
          leading: const AppIcon(AppIcons.move, color: AppColors.accentColor),
          title: AppText.moveGameTitle,
          subtitle: AppText.moveGameHint,
          value: '${widget.expansionsService.separatePlays(widget.boardGameId).length}',
          hasSeparator: false,
          onTap: isBusy ? null : _move,
        ),
      );

  Future<void> _move() async {
    final target = await Navigator.push<BoardGameDetails>(
      context,
      MaterialPageRoute<BoardGameDetails>(
        settings: const RouteSettings(name: PickGamePage.pageRoute),
        builder: (_) => PickGamePage(
          boardGamesStore: widget.boardGamesStore,
          playthroughsStore: widget.playthroughsStore,
          title: AppText.moveGamePick,
          hiddenGameId: widget.boardGameId,
        ),
      ),
    );
    final game = widget.boardGamesStore.allBoardGamesMap[widget.boardGameId];
    if (target == null || game == null || !mounted) {
      return;
    }

    final messenger = ScaffoldMessenger.of(context);
    void show(String message) => messenger.showSnackBar(SnackBar(content: Text(message)));
    if (!widget.expansionsService.canMoveGame(game, target)) {
      show(AppText.moveGameScoredDifferently);
      return;
    }

    final plays = formatPlays(widget.expansionsService.separatePlays(game.id).length);
    final isWholeGame = await showAppMenu<bool>(
      context,
      title: target.name,
      header: Text(
        sprintf(AppText.moveGameConfirmFormat, [plays, game.name]),
        style: AppTheme.theme.textTheme.bodyMedium,
      ),
      options: const [
        MenuOption(
          value: true,
          title: AppText.moveGameAll,
          subtitle: AppText.moveGameAllHint,
          icon: AppIcons.move,
        ),
        MenuOption(
          value: false,
          title: AppText.moveGamePlays,
          subtitle: AppText.moveGamePlaysHint,
          icon: AppIcons.plays,
        ),
      ],
    );
    if (isWholeGame == null || !mounted) {
      return;
    }

    final navigator = Navigator.of(context);
    var isMoved = false;
    await run(() async {
      isMoved = await widget.expansionsService
          .moveGame(game.id, target.id, isWholeGame: isWholeGame);
    });
    show(isMoved ? sprintf(AppText.moveGameDoneFormat, [plays, target.name]) : AppText.moveGameFailed);
    if (isMoved) {
      // This page is about the game that has just been emptied
      navigator.popUntil((route) => route.isFirst);
    }
  }
}
