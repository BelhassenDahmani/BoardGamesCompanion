import 'package:flutter/material.dart';
import 'package:flutter_mobx/flutter_mobx.dart';
import 'package:mobx/mobx.dart';

import '../../common/app_colors.dart';
import '../../common/app_icons.dart';
import '../../common/app_text.dart';
import '../../common/app_theme.dart';
import '../../common/dimensions.dart';
import '../../extensions/string_extensions.dart';
import '../../models/hive/player.dart';
import '../../models/playthroughs/playthrough_players_selection_result.dart';
import '../../utilities/players_sorting.dart';
import '../../widgets/common/app_icon.dart';
import '../../widgets/common/bgc_checkbox.dart';
import '../../widgets/common/bgc_search_field.dart';
import '../../widgets/player/player_avatar.dart';
import '../../widgets/player/players_sort_menu.dart';
import 'playthrough_players_selection_view_model.dart';

class PlahtyroughPlayersSelectionPage extends StatefulWidget {
  const PlahtyroughPlayersSelectionPage({
    required this.viewModel,
    this.selectedPlayers = const [],
    super.key,
  });

  final PlaythroughPlayersSelectionViewModel viewModel;

  /// Whoever was picked before, ticked and shown first.
  final List<Player> selectedPlayers;

  static const String pageRoute = '/playthroughPlayersSelection';

  @override
  State<PlahtyroughPlayersSelectionPage> createState() => _PlahtyroughPlayersSelectionPageState();
}

class _PlahtyroughPlayersSelectionPageState extends State<PlahtyroughPlayersSelectionPage> {
  int get _numberOfPlayerColumns => 4;

  final _searchController = TextEditingController();

  // The usual players should be there without any scrolling
  PlayersSort _sort = PlayersSort.mostPlayed;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();

    for (final player in widget.selectedPlayers) {
      widget.viewModel.togglePlayerSelection(player);
    }
    widget.viewModel.loadPlayers();
  }

  @override
  Widget build(BuildContext context) {
    final playerAvatarSize = MediaQuery.of(context).size.width / _numberOfPlayerColumns;

    return SafeArea(
      child: Scaffold(
        appBar: AppBar(
          title: const Text(
            AppText.playthroughPlayersSelectionPageTitle,
            style: AppTheme.titleTextStyle,
          ),
        ),
        body: Padding(
          padding: const EdgeInsets.all(Dimensions.standardSpacing),
          child: Observer(
            builder: (_) {
              switch (widget.viewModel.futureLoadPlayers?.status ?? FutureStatus.pending) {
                case FutureStatus.pending:
                case FutureStatus.rejected:
                  return const SizedBox.shrink();
                case FutureStatus.fulfilled:
                  final players = widget.viewModel.players
                      .where((player) => matchesSearchQuery(
                            '${player.name} ${player.bggName ?? ''}',
                            _searchController.text,
                          ))
                      .toList();
                  return Column(
                    children: [
                      BgcSearchField(
                        controller: _searchController,
                        hintText: AppText.playerPageSearchHintText,
                        onChanged: (_) => setState(() {}),
                      ),
                      PlayersSortMenu(
                        sort: _sort,
                        onChanged: (sort) => setState(() => _sort = sort),
                      ),
                      Expanded(
                        child: _Players(
                          players: _selectedFirst(
                            sortPlayers(players, _sort, widget.viewModel.playthroughs),
                          ),
                          selectedPlayersMap: widget.viewModel.selectedPlayersMap,
                          numberOfPlayerColumns: _numberOfPlayerColumns,
                          playerAvatarSize: playerAvatarSize,
                          togglePlayerSelection: (player) =>
                              widget.viewModel.togglePlayerSelection(player),
                        ),
                      ),
                    ],
                  );
              }
            },
          ),
        ),
        floatingActionButton: Observer(
          builder: (_) {
            return FloatingActionButton(
              onPressed: widget.viewModel.hasSelectedPlayers ? () async => _navigateBack() : null,
              backgroundColor: widget.viewModel.hasSelectedPlayers
                  ? AppColors.accentColor
                  : AppColors.disabledFloatinActionButtonColor,
              child: const AppIcon(AppIcons.check),
            );
          },
        ),
      ),
    );
  }

  /// Goes by the earlier choice, so that nobody moves away under the finger.
  List<Player> _selectedFirst(List<Player> players) {
    final selectedIds = widget.selectedPlayers.map((player) => player.id).toSet();
    return [
      ...players.where((player) => selectedIds.contains(player.id)),
      ...players.where((player) => !selectedIds.contains(player.id)),
    ];
  }

  void _navigateBack() {
    Navigator.pop(
      context,
      PlaythroughPlayersSelectionResult.selectedPlayers(
        players: widget.viewModel.selectedPlayersMap.values.toList(),
      ),
    );
  }
}

class _Players extends StatelessWidget {
  const _Players({
    required this.players,
    required this.selectedPlayersMap,
    required this.numberOfPlayerColumns,
    required this.playerAvatarSize,
    required this.togglePlayerSelection,
  });

  final List<Player> players;
  final Map<String, Player> selectedPlayersMap;
  final int numberOfPlayerColumns;
  final double playerAvatarSize;
  final void Function(Player) togglePlayerSelection;

  @override
  Widget build(BuildContext context) {
    return GridView.count(
      crossAxisCount: numberOfPlayerColumns,
      crossAxisSpacing: Dimensions.standardSpacing,
      mainAxisSpacing: Dimensions.standardSpacing,
      children: [
        for (final player in players)
          Stack(
            children: <Widget>[
              PlayerAvatar(
                player: player,
                avatarImageSize: Size(playerAvatarSize, playerAvatarSize),
                onTap: () => togglePlayerSelection(player),
              ),
              Align(
                alignment: Alignment.topRight,
                child: Observer(
                  builder: (_) {
                    return BgcCheckbox(
                      isChecked: selectedPlayersMap.containsKey(player.id),
                      onChanged: (isChecked) => togglePlayerSelection(player),
                    );
                  },
                ),
              ),
            ],
          ),
      ],
    );
  }
}
