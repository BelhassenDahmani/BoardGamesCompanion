import 'package:flutter/material.dart';
import 'package:flutter_mobx/flutter_mobx.dart';

import '../../common/app_icons.dart';
import '../../common/app_text.dart';
import '../../common/app_theme.dart';
import '../../models/community/community_media.dart';
import '../../models/hive/board_game_details.dart';
import '../../services/community_client.dart';
import '../../stores/community_media_store.dart';
import '../../stores/community_store.dart';
import '../../widgets/common/app_icon.dart';
import '../../widgets/player_statistics/player_statistics_row.dart';
import '../../widgets/player_statistics/statistics_card.dart';
import 'add_guide_page.dart';
import 'community_widgets.dart';
import 'guide_row.dart';
import 'guides_tab.dart';

/// The guides for one game, on its page.
class GameGuidesCard extends StatefulWidget {
  const GameGuidesCard({
    required this.store,
    required this.mediaStore,
    required this.boardGame,
    super.key,
  });

  final CommunityStore store;
  final CommunityMediaStore mediaStore;
  final BoardGameDetails boardGame;

  @override
  State<GameGuidesCard> createState() => _GameGuidesCardState();
}

class _GameGuidesCardState extends State<GameGuidesCard> with CommunityActions {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  /// The page of a game works without a connection, so this doesn't complain.
  Future<void> _load() async {
    try {
      await widget.mediaStore.loadAllGuides();
    } on CommunityException {
      return;
    }
  }

  @override
  Widget build(BuildContext context) => Observer(
        builder: (context) {
          final guides =
              widget.mediaStore.guidesFor(widget.boardGame.id, widget.boardGame.name);
          return StatisticsCard(
            title: AppText.communityGuides,
            count: guides.isEmpty ? null : guides.length,
            children: [
              if (isBusy) const LinearProgressIndicator(),
              if (guides.isEmpty)
                Text(AppText.guidesHint, style: AppTheme.theme.textTheme.titleMedium),
              for (final guide in guides)
                GuideRow(
                  guide: guide,
                  onDelete:
                      canDeleteGuide(widget.store, guide) ? () => _delete(guide) : null,
                ),
              PlayerStatisticsRow(
                leading: const AppIcon(AppIcons.add),
                title: AppText.guidesAdd,
                hasSeparator: false,
                onTap: () => openAddGuidePage(
                  context,
                  store: widget.store,
                  mediaStore: widget.mediaStore,
                  gameId: widget.boardGame.id,
                  gameName: widget.boardGame.name,
                ),
              ),
            ],
          );
        },
      );

  Future<void> _delete(GameGuide guide) async {
    if (await confirm(AppText.delete, guide.title) && mounted) {
      await run(() => widget.mediaStore.deleteGuide(guide));
    }
  }
}
