import 'package:flutter/material.dart';
import 'package:flutter_mobx/flutter_mobx.dart';
import 'package:sprintf/sprintf.dart';

import '../../common/app_colors.dart';
import '../../common/app_icons.dart';
import '../../common/app_text.dart';
import '../../models/community/community_models.dart';
import '../../stores/game_owners_store.dart';
import '../../widgets/common/app_icon.dart';
import '../../widgets/player/owner_widgets.dart';
import '../../widgets/player_statistics/player_statistics_row.dart';

/// Who can bring the game of a table.
class TableOwnersRow extends StatelessWidget {
  const TableOwnersRow({
    required this.ownersStore,
    required this.communityId,
    required this.gameName,
    required this.gameId,
    required this.players,
    super.key,
  });

  static const double _avatarSize = 40;

  final GameOwnersStore ownersStore;
  final String communityId;
  final String gameName;
  final String? gameId;

  /// Whoever sits at the table.
  final Iterable<CommunityUser> players;

  @override
  Widget build(BuildContext context) => Observer(
        builder: (_) {
          final owners = ownersStore.ownersAround(communityId, gameName, gameId: gameId);
          final atTable = players.map((user) => ownersStore.ofUser(user)).toSet();
          final bringers = owners.where((owner) => atTable.contains(owner)).toList();
          final others = owners.where((owner) => !atTable.contains(owner)).toList();
          return PlayerStatisticsRow(
            leading: owners.isEmpty
                ? const AppIcon(AppIcons.games, color: AppColors.accentColor)
                : OwnerAvatars(
                    owners: bringers.isEmpty ? others : bringers,
                    size: _avatarSize,
                  ),
            title: owners.isEmpty
                ? AppText.tableNoOwners
                : bringers.isEmpty
                    ? AppText.tableNobodyBrings
                    : sprintf(AppText.tableBringFormat, [bringers.names]),
            subtitle: others.isEmpty
                ? null
                : sprintf(
                    bringers.isEmpty ? AppText.tableOwnersFormat : AppText.tableAlsoFormat,
                    [others.names],
                  ),
          );
        },
      );
}
