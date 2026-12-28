import 'package:flutter/material.dart';
import 'package:sprintf/sprintf.dart';

import '../../common/app_colors.dart';
import '../../common/app_icons.dart';
import '../../common/app_text.dart';
import '../../models/community/game_champion.dart';
import '../../widgets/common/app_icon.dart';
import '../../widgets/player_statistics/player_statistics_row.dart';
import '../../widgets/player_statistics/statistics_card.dart';

class CrownIcon extends StatelessWidget {
  const CrownIcon({this.size = 20, this.color = AppColors.accentColor, super.key});

  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) => AppIcon(AppIcons.crown, size: size, color: color);
}

String formatChampion(GameChampion champion) => sprintf(
      AppText.championWinRateFormat,
      [champion.user.name, (champion.record.winRate * 100).round()],
    );

/// Tells who is the one to beat at a game.
class ChampionRow extends StatelessWidget {
  const ChampionRow({required this.champion, super.key});

  final GameChampion champion;

  @override
  Widget build(BuildContext context) => PlayerStatisticsRow(
        leading: const CrownIcon(),
        title: sprintf(AppText.championFormat, [champion.user.name]),
        subtitle: formatWinsOutOf(champion.record),
        value: formatWinRate(champion.record),
      );
}

/// The crowns of a member.
class CrownsCard extends StatelessWidget {
  const CrownsCard({required this.crowns, super.key});

  final List<GameChampion> crowns;

  @override
  Widget build(BuildContext context) => StatisticsCard(
        title: AppText.championCrowns,
        count: crowns.length,
        children: [
          for (final crown in crowns)
            PlayerStatisticsRow(
              leading: const CrownIcon(),
              title: crown.gameName,
              subtitle: formatWinsOutOf(crown.record),
              value: formatWinRate(crown.record),
            ),
        ],
      );
}
