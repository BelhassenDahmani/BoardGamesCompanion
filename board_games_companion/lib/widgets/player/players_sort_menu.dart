import 'package:flutter/material.dart';

import '../../common/dimensions.dart';
import '../../utilities/players_sorting.dart';
import '../player_statistics/play_stats_filter_bar.dart';

class PlayersSortMenu extends StatelessWidget {
  const PlayersSortMenu({
    required this.sort,
    required this.onChanged,
    super.key,
  });

  final PlayersSort sort;
  final ValueChanged<PlayersSort> onChanged;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(
          left: Dimensions.standardSpacing,
          bottom: Dimensions.standardSpacing,
        ),
        child: Align(
          alignment: Alignment.centerLeft,
          child: StatsFilterMenu<PlayersSort>(
            value: sort,
            label: playersSortLabel(sort),
            options: {for (final sort in PlayersSort.values) sort: playersSortLabel(sort)},
            onSelected: (sort) => onChanged(sort),
          ),
        ),
      );
}
