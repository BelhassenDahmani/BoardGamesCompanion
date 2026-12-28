import 'package:flutter/material.dart';
import 'package:flutter_mobx/flutter_mobx.dart';

import '../../common/app_icons.dart';
import '../../common/app_text.dart';
import '../../common/dimensions.dart';
import '../../models/hive/board_game_details.dart';
import '../../services/expansions_service.dart';
import '../player_statistics/play_stats_filter_bar.dart';
import '../player_statistics/search_selection_page.dart';
import '../player_statistics/statistics_card.dart';

/// Lets the user tick the expansions that were used in a play of a base game.
///
/// Takes no space when the game has no expansions.
class ExpansionsSelector extends StatelessWidget {
  const ExpansionsSelector({
    required this.baseGameId,
    required this.expansionsService,
    required this.selectedIds,
    required this.onChanged,
    super.key,
  });

  final String baseGameId;
  final ExpansionsService expansionsService;
  final Set<String> selectedIds;
  final ValueChanged<Set<String>> onChanged;

  @override
  Widget build(BuildContext context) => Observer(
        builder: (context) {
          final expansions = expansionsService.expansionsOf(baseGameId);
          if (expansions.isEmpty) {
            return const SizedBox.shrink();
          }

          // BGG knows plenty of expansions that the user doesn't have
          bool isListed(BoardGameDetails expansion) =>
              expansion.isInAnyCollection || selectedIds.contains(expansion.id);
          final otherExpansions =
              expansions.where((expansion) => !isListed(expansion)).toList();

          return StatisticsCard(
            title: AppText.expansionsUsed,
            children: [
              Wrap(
                spacing: Dimensions.standardSpacing,
                runSpacing: Dimensions.standardSpacing,
                children: [
                  for (final expansion in expansions.where((expansion) => isListed(expansion)))
                    InkWell(
                      onTap: () => _toggle(expansion.id),
                      child: StatsFilterChip(
                        label: expansion.name,
                        isActive: selectedIds.contains(expansion.id),
                        icon: selectedIds.contains(expansion.id)
                            ? AppIcons.checked
                            : AppIcons.unchecked,
                      ),
                    ),
                  if (otherExpansions.isNotEmpty)
                    InkWell(
                      onTap: () async => _pickOther(context, otherExpansions),
                      child: const StatsFilterChip(
                        label: AppText.expansionsOther,
                        icon: AppIcons.search,
                      ),
                    ),
                ],
              ),
            ],
          );
        },
      );

  void _toggle(String expansionId) => onChanged(
        selectedIds.contains(expansionId)
            ? ({...selectedIds}..remove(expansionId))
            : {...selectedIds, expansionId},
      );

  Future<void> _pickOther(BuildContext context, List<BoardGameDetails> expansions) async {
    final expansion = await Navigator.push<BoardGameDetails>(
      context,
      MaterialPageRoute<BoardGameDetails>(
        settings: const RouteSettings(name: SearchSelectionPage.gamesPageRoute),
        builder: (_) => SearchSelectionPage<BoardGameDetails>(
          title: AppText.expansionsPickExpansion,
          searchHint: AppText.expansionsSearchHint,
          items: expansions,
          nameOf: (expansion) => expansion.name,
        ),
      ),
    );
    if (expansion != null) {
      onChanged({...selectedIds, expansion.id});
    }
  }
}
