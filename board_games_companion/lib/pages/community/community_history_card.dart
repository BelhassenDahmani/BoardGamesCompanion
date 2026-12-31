import 'package:flutter/material.dart';
import 'package:flutter_mobx/flutter_mobx.dart';
import 'package:sprintf/sprintf.dart';

import '../../common/app_colors.dart';
import '../../common/app_icons.dart';
import '../../common/app_text.dart';
import '../../common/app_theme.dart';
import '../../common/dimensions.dart';
import '../../models/community/shared_play.dart';
import '../../stores/community_plays_store.dart';
import '../../widgets/common/app_icon.dart';
import '../../widgets/common/elevated_icon_button.dart';
import '../../widgets/player_statistics/play_stats_filter_bar.dart';
import '../../widgets/player_statistics/player_statistics_row.dart';
import '../../widgets/player_statistics/statistics_card.dart';
import 'community_widgets.dart';

/// Offers the plays with the user that others have recorded, for as long as there are any.
class CommunityHistoryCard extends StatefulWidget {
  const CommunityHistoryCard({required this.playsStore, this.canHide = false, super.key});

  final CommunityPlaysStore playsStore;
  final bool canHide;

  @override
  State<CommunityHistoryCard> createState() => _CommunityHistoryCardState();
}

class _CommunityHistoryCardState extends State<CommunityHistoryCard> with CommunityActions {
  int? _added;

  @override
  Widget build(BuildContext context) => Observer(
        builder: (context) {
          final plays = widget.playsStore.playsToImport;
          final isHidden = widget.canHide && widget.playsStore.isImportHidden;
          if (!isBusy && (plays.isEmpty || isHidden)) {
            return const SizedBox.shrink();
          }

          return StatisticsCard(
            title: AppText.historyImportTitle,
            children: [
              if (isBusy) ...[
                const LinearProgressIndicator(),
                const SizedBox(height: Dimensions.standardSpacing),
                Text(sprintf(AppText.historyImportProgressFormat, [formatPlays(_added ?? 0)])),
              ] else ...[
                Text(
                  sprintf(AppText.historyImportHintFormat, [formatPlays(plays.length)]),
                  style: AppTheme.theme.textTheme.titleMedium,
                ),
                const SizedBox(height: Dimensions.standardSpacing),
                Wrap(
                  alignment: WrapAlignment.end,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: Dimensions.standardSpacing,
                  children: [
                    if (widget.canHide)
                      CommunityTextButton(
                        title: AppText.setupHide,
                        color: AppColors.secondaryTextColor,
                        onPressed: () => widget.playsStore.hideImport(),
                      ),
                    ElevatedIconButton(
                      title: AppText.historyImportButton,
                      icon: const AppIcon(AppIcons.download, color: AppColors.onAccentColor),
                      onPressed: () => _import(plays),
                    ),
                  ],
                ),
              ],
            ],
          );
        },
      );

  Future<void> _import(List<SharedPlay> plays) async {
    final messenger = ScaffoldMessenger.of(context);
    final games = plays.map((play) => play.gameName.trim().toLowerCase()).toSet().length;
    final newPlayers = widget.playsStore.newPlayersIn(plays);
    final isConfirmed = await confirm(
      AppText.historyImportButton,
      [
        sprintf(AppText.historyImportConfirmFormat, [formatPlays(plays.length), games]),
        if (newPlayers.isNotEmpty)
          sprintf(AppText.historyImportPlayersFormat, [newPlayers.join(', ')]),
        AppText.historyImportLimits,
      ].join('\n\n'),
    );
    if (!isConfirmed || !mounted) {
      return;
    }

    var failed = 0;
    await run(() async {
      failed = await widget.playsStore.importPlays(plays, onProgress: (added) {
        if (mounted) {
          setState(() => _added = added);
        }
      });
    });
    messenger.showSnackBar(SnackBar(
      content: Text([
        sprintf(AppText.historyImportDoneFormat, [formatPlays(plays.length - failed)]),
        if (failed > 0) ...[
          sprintf(AppText.bggImportFailedFormat, [failed]),
          if (widget.playsStore.importError case final error?) '$error',
        ],
      ].join(' ')),
    ));
  }
}
