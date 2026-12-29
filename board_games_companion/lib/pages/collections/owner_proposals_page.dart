import 'package:flutter/material.dart';
import 'package:flutter_mobx/flutter_mobx.dart';
import 'package:sprintf/sprintf.dart';

import '../../common/app_colors.dart';
import '../../common/app_icons.dart';
import '../../common/app_text.dart';
import '../../common/app_theme.dart';
import '../../common/dimensions.dart';
import '../../extensions/string_extensions.dart';
import '../../models/hive/board_game_details.dart';
import '../../stores/game_owners_store.dart';
import '../../widgets/board_games/games_sliver.dart';
import '../../widgets/common/app_icon.dart';
import '../../widgets/common/bgc_search_field.dart';
import '../../widgets/common/default_icon.dart';
import '../../widgets/common/elevated_icon_button.dart';
import '../../widgets/common/page_container.dart';
import '../../widgets/player_statistics/player_statistics_row.dart';

/// Asks whether the friends who share a game in a community own the one in Friends Games.
class OwnerProposalsPage extends StatefulWidget {
  const OwnerProposalsPage({required this.ownersStore, required this.boardGames, super.key});

  static const String pageRoute = '/ownerProposals';

  final GameOwnersStore ownersStore;
  final List<BoardGameDetails> boardGames;

  @override
  State<OwnerProposalsPage> createState() => _OwnerProposalsPageState();
}

class _OwnerProposalsPageState extends State<OwnerProposalsPage> {
  final _searchController = TextEditingController();

  GameOwnersStore get _store => widget.ownersStore;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          title: const Text(AppText.ownersProposalsTitle, style: AppTheme.titleTextStyle),
        ),
        body: SafeArea(
          child: PageContainer(
            child: Observer(
              builder: (_) {
                final proposals = [
                  for (final boardGame in widget.boardGames)
                    for (final owner in _store.proposedOwnersOf(boardGame))
                      if (matchesSearchQuery(
                        '${boardGame.name} ${owner.name}',
                        _searchController.text,
                      ))
                        (boardGame, owner),
                ];
                return ListView(
                  padding: const EdgeInsets.all(Dimensions.standardSpacing),
                  children: [
                    const Text(AppText.ownersProposalsHint),
                    BgcSearchField(
                      controller: _searchController,
                      hintText: AppText.collectionsSearchHintText,
                      onChanged: (_) => setState(() {}),
                    ),
                    if (proposals.isEmpty)
                      const Text(AppText.ownersProposalsNone)
                    else if (_searchController.text.trim().isEmpty)
                      Center(
                        child: ElevatedIconButton(
                          title: AppText.ownersAcceptAll,
                          icon: const DefaultIcon(AppIcons.check),
                          onPressed: () => _store.acceptAll(widget.boardGames),
                        ),
                      ),
                    for (final (boardGame, owner) in proposals) _proposal(boardGame, owner),
                  ],
                );
              },
            ),
          ),
        ),
      );

  Widget _proposal(BoardGameDetails boardGame, GameOwner owner) => Row(
        children: [
          Expanded(
            child: PlayerStatisticsRow(
              leading: GamePhoto(id: boardGame.id, imageUrl: boardGame.thumbnailUrl),
              title: boardGame.name,
              subtitle: sprintf(AppText.ownersMaybeFormat, [owner.name]),
            ),
          ),
          IconButton(
            icon: const AppIcon(AppIcons.check, color: AppColors.greenColor),
            tooltip: sprintf(AppText.ownersAcceptFormat, [owner.name, boardGame.name]),
            onPressed: () =>
                _store.setOwners(boardGame, [..._store.ownersOf(boardGame), owner]),
          ),
          IconButton(
            icon: const AppIcon(AppIcons.close, color: AppColors.redColor),
            tooltip: sprintf(AppText.ownersRefuseFormat, [owner.name, boardGame.name]),
            onPressed: () => _store.refuse(boardGame, owner),
          ),
        ],
      );
}
