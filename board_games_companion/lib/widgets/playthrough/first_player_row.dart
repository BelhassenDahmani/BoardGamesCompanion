import 'package:flutter/material.dart';

import '../../common/app_colors.dart';
import '../../common/app_icons.dart';
import '../../common/app_text.dart';
import '../../common/app_theme.dart';
import '../../common/dimensions.dart';
import '../../models/hive/player.dart';
import '../../pages/finger_picker/finger_picker_page.dart';
import '../player/player_image.dart';
import '../player_statistics/play_stats_filter_bar.dart';

/// Who starts, tapped or drawn with the fingers. One thin line, the players scroll sideways when
/// they don't fit.
class FirstPlayerRow extends StatelessWidget {
  const FirstPlayerRow({
    required this.players,
    required this.firstPlayerId,
    required this.onChanged,
    super.key,
  });

  final List<Player> players;
  final String? firstPlayerId;
  final ValueChanged<String?> onChanged;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(left: Dimensions.standardSpacing),
        child: Row(
          spacing: Dimensions.standardSpacing,
          children: [
            InkWell(
              onTap: () => _draw(context),
              child: StatsFilterChip(
                label: AppText.fingerPickerTitle,
                icon: AppIcons.whoStarts,
                isActive: true,
              ),
            ),
            Expanded(
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    for (final player in players)
                      _FirstPlayerButton(
                        player: player,
                        isFirst: player.id == firstPlayerId,
                        onTap: () => onChanged(player.id == firstPlayerId ? null : player.id),
                      ),
                  ],
                ),
              ),
            ),
          ],
        ),
      );

  Future<void> _draw(BuildContext context) async {
    final player = await Navigator.push<Player>(
      context,
      MaterialPageRoute<Player>(
        settings: const RouteSettings(name: FingerPickerPage.pageRoute),
        builder: (_) => FingerPickerPage(players: players),
      ),
    );
    if (player != null) {
      onChanged(player.id);
    }
  }
}

class _FirstPlayerButton extends StatelessWidget {
  const _FirstPlayerButton({required this.player, required this.isFirst, required this.onTap});

  static const double _avatarSize = 24;

  final Player player;
  final bool isFirst;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => InkWell(
        onTap: onTap,
        child: Padding(
          // Makes a thin button easy to hit
          padding: const EdgeInsets.symmetric(
            horizontal: Dimensions.quarterStandardSpacing,
            vertical: Dimensions.standardSpacing,
          ),
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: AppColors.primaryColor,
              borderRadius: BorderRadius.circular(_avatarSize),
              border: Border.all(
                color: isFirst ? AppColors.accentColor : AppColors.lineColor,
              ),
            ),
            child: Padding(
              padding: const EdgeInsets.only(right: Dimensions.standardSpacing),
              child: Row(
                spacing: Dimensions.halfStandardSpacing,
                children: [
                  ClipOval(
                    child: SizedBox.square(
                      dimension: _avatarSize,
                      child: PlayerImage(
                        player: player,
                        avatarImageSize: const Size.square(_avatarSize),
                      ),
                    ),
                  ),
                  Text(
                    player.name ?? '',
                    style: AppTheme.theme.textTheme.titleMedium?.copyWith(
                      color: isFirst ? AppColors.accentColorLight : AppColors.defaultTextColor,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
}
