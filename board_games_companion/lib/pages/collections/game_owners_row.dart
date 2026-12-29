import 'package:flutter/material.dart';
import 'package:flutter_mobx/flutter_mobx.dart';
import 'package:sprintf/sprintf.dart';

import '../../common/app_colors.dart';
import '../../common/app_icons.dart';
import '../../common/app_text.dart';
import '../../common/dimensions.dart';
import '../../models/hive/board_game_details.dart';
import '../../stores/board_games_store.dart';
import '../../stores/game_owners_store.dart';
import '../../widgets/common/app_icon.dart';
import '../../widgets/player/owner_widgets.dart';
import '../../widgets/player_statistics/player_statistics_row.dart';
import 'owners_dialog.dart';

/// Lets the user say whose the game is. One that is in no collection yet joins the ones of friends.
Future<void> pickOwners(
  BuildContext context,
  GameOwnersStore ownersStore,
  BoardGameDetails boardGame, {
  BoardGamesStore? boardGamesStore,
}) async {
  final owners = await showDialog<List<GameOwner>>(
    context: context,
    builder: (_) => OwnersDialog(
      gameName: boardGame.name,
      candidates: ownersStore.candidatesFor(boardGame),
      owners: ownersStore.ownersOf(boardGame),
      proposedOwners: ownersStore.proposedOwnersOf(boardGame),
    ),
  );
  if (owners == null) {
    return;
  }

  await ownersStore.setOwners(boardGame, owners);
  if (owners.isNotEmpty && !(boardGame.isOwned ?? false) && !(boardGame.isFriends ?? false)) {
    await boardGamesStore?.addOrUpdateBoardGame(boardGame.copyWith(isFriends: true));
  }
}

/// Who has the game, at the top of its page.
class GameOwnersRow extends StatelessWidget {
  const GameOwnersRow({
    required this.ownersStore,
    required this.boardGamesStore,
    required this.boardGameId,
    super.key,
  });

  static const double _avatarSize = 40;

  final GameOwnersStore ownersStore;
  final BoardGamesStore boardGamesStore;
  final String boardGameId;

  @override
  Widget build(BuildContext context) => Observer(
        builder: (context) {
          final boardGame = boardGamesStore.allBoardGamesMap[boardGameId];
          if (boardGame == null) {
            return const SizedBox.shrink();
          }

          final friends = ownersStore.ownersOf(boardGame);
          final owners = [if (boardGame.isOwned ?? false) ownersStore.me, ...friends];
          final proposedOwners = ownersStore.proposedOwnersOf(boardGame);
          final hasProposals = friends.isEmpty && proposedOwners.isNotEmpty;
          return Padding(
            padding: const EdgeInsets.symmetric(horizontal: Dimensions.standardSpacing),
            child: PlayerStatisticsRow(
              leading: owners.isEmpty
                  ? const AppIcon(AppIcons.friendsGames, color: AppColors.accentColor)
                  : OwnerAvatars(owners: owners, size: _avatarSize),
              title: owners.isEmpty
                  ? AppText.ownersUnknown
                  : sprintf(AppText.ownersFormat, [owners.names]),
              subtitle: hasProposals
                  ? sprintf(AppText.ownersMaybeFormat, [proposedOwners.names])
                  : friends.isEmpty
                      ? AppText.ownersTapToAdd
                      : AppText.ownersTapToChange,
              onTap: () => pickOwners(
                context,
                ownersStore,
                boardGame,
                boardGamesStore: boardGamesStore,
              ),
            ),
          );
        },
      );
}
