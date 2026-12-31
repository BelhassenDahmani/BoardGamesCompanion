import 'package:flutter/material.dart';
import 'package:flutter_mobx/flutter_mobx.dart';
import 'package:intl/intl.dart';
import 'package:sprintf/sprintf.dart';

import '../../common/app_icons.dart';
import '../../common/app_text.dart';
import '../../common/app_theme.dart';
import '../../common/dimensions.dart';
import '../../extensions/string_extensions.dart';
import '../../models/hive/playthrough.dart';
import '../../models/navigation/edit_playthrough_page_arguments.dart';
import '../../pages/edit_playthrough/edit_playthrough_page.dart';
import '../../stores/board_games_store.dart';
import '../../stores/playthroughs_store.dart';
import '../common/default_icon.dart';
import '../common/elevated_icon_button.dart';
import '../player_statistics/statistics_card.dart';

/// Plays that still go on or are paused, as they are missing in the statistics.
class UnfinishedPlaysCard extends StatelessWidget {
  const UnfinishedPlaysCard({
    required this.playthroughsStore,
    required this.boardGamesStore,
    required this.goBackPageRoute,
    this.gameName,
    super.key,
  });

  final PlaythroughsStore playthroughsStore;
  final BoardGamesStore boardGamesStore;
  final String goBackPageRoute;

  /// Null for all games.
  final String? gameName;

  @override
  Widget build(BuildContext context) => Observer(
        builder: (context) {
          final gamesById = boardGamesStore.allBoardGamesMap;
          final plays = [
            for (final play in playthroughsStore.ongoingPlaythroughs)
              if (gamesById[play.boardGameId]?.name case final name?
                  when gameName == null || normalizeName(name) == normalizeName(gameName!))
                (play: play, name: name),
          ];
          return plays.isEmpty
              ? const SizedBox.shrink()
              : StatisticsCard(
                  title: AppText.playsUnfinishedTitle,
                  children: [
                    Text(AppText.playsUnfinishedHint, style: AppTheme.theme.textTheme.titleMedium),
                    for (final (:play, :name) in plays) ...[
                      const SizedBox(height: Dimensions.standardSpacing),
                      Text(
                        sprintf(AppText.playsUnfinishedFormat, [
                          name,
                          DateFormat('d MMM y').format(play.startDate.toLocal()),
                        ]),
                        style: AppTheme.theme.textTheme.bodyLarge,
                      ),
                      ElevatedIconButton(
                        title: AppText.playOpenToFinish,
                        icon: const DefaultIcon(AppIcons.stop),
                        onPressed: () => _open(context, play),
                      ),
                    ],
                  ],
                );
        },
      );

  Future<void> _open(BuildContext context, Playthrough play) => Navigator.pushNamed(
        context,
        EditPlaythroughPage.pageRoute,
        arguments: EditPlaythroughPageArguments(
          playthroughId: play.id,
          boardGameId: play.boardGameId,
          goBackPageRoute: goBackPageRoute,
        ),
      );
}
