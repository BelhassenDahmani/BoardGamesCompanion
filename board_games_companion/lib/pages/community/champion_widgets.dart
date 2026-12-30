import 'package:flutter/material.dart';
import 'package:sprintf/sprintf.dart';

import '../../common/app_colors.dart';
import '../../common/app_icons.dart';
import '../../common/app_text.dart';
import '../../common/app_theme.dart';
import '../../common/dimensions.dart';
import '../../models/community/community_models.dart';
import '../../models/community/game_champion.dart';
import '../../models/community/shared_play.dart';
import '../../models/navigation/player_statistics_page_arguments.dart';
import '../../models/play_stats_filter.dart';
import '../../stores/community_plays_store.dart';
import '../../utilities/game_champions_calculator.dart';
import '../../utilities/shared_plays_converter.dart';
import '../../widgets/board_games/games_sliver.dart';
import '../../widgets/common/app_icon.dart';
import '../../widgets/player_statistics/play_stats_filter_bar.dart';
import '../../widgets/player_statistics/player_statistics_row.dart';
import '../../widgets/player_statistics/statistics_card.dart';
import '../player_statistics/player_plays_page.dart';
import '../player_statistics/player_statistics_view_model.dart';
import 'community_widgets.dart';
import 'package:flutter_mobx/flutter_mobx.dart';
import 'package:collection/collection.dart';

class CrownIcon extends StatelessWidget {
  const CrownIcon({this.size = 26, this.color = AppColors.accentColor, super.key});

  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) => AppIcon(AppIcons.crown, size: size, color: color);
}

/// A member who wears the crown.
class CrownedAvatar extends StatelessWidget {
  const CrownedAvatar({required this.user, this.size = 38, super.key});

  static const double _crownRatio = 0.66;

  /// How far the crown rises above the head.
  static const double _rise = 0.36;

  final CommunityUser user;
  final double size;

  @override
  Widget build(BuildContext context) => SizedBox(
        width: size,
        height: size * (1 + _rise),
        child: Stack(
          alignment: Alignment.topCenter,
          children: [
            Positioned(
              top: size * _rise,
              child: DecoratedBox(
                position: DecorationPosition.foreground,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: AppColors.accentColor, width: 2),
                ),
                child: CommunityUserAvatar(user: user, size: size),
              ),
            ),
            // The dark edge keeps it apart from bright photos
            CrownIcon(size: size * _crownRatio + 3, color: AppColors.primaryColor),
            Positioned(top: 1.5, child: CrownIcon(size: size * _crownRatio)),
          ],
        ),
      );
}

String formatChampion(GameChampion champion) => sprintf(
      AppText.championWinRateFormat,
      [champion.user.name, (champion.record.winRate * 100).round()],
    );

/// The plays that have led to the crown, won or lost.
Future<void> showChampionPlays(
  BuildContext context,
  CommunityPlaysStore playsStore,
  GameChampion champion,
) =>
    showPlaysOf(context, playsStore.playsAround(champion), champion);

/// The [plays] of a game that the one with the crown, or closest to it, took part in.
Future<void> showPlaysOf(
  BuildContext context,
  List<SharedPlay> plays,
  GameChampion champion,
) async {
  final viewModel = PlayerStatisticsViewModel.shared(ConvertedSharedPlays(plays));
  final player = viewModel.player(champion.user.id);
  final boardGame = viewModel.playedGames.firstWhereOrNull(
    (boardGame) => championKeyOf(boardGame.name) == championKeyOf(champion.gameName),
  );
  if (player == null || boardGame == null) {
    return;
  }

  await Navigator.pushNamed(
    context,
    PlayerPlaysPage.pageRoute,
    arguments: PlayerPlaysPageArguments(
      player: player,
      filter: PlayStatsFilter(boardGameId: boardGame.id),
      isElsewhere: true,
      source: viewModel,
    ),
  );
}

/// Tells who is the one to beat at a game. Leads to the plays.
class ChampionRow extends StatelessWidget {
  const ChampionRow({required this.champion, required this.playsStore, super.key});

  final GameChampion champion;
  final CommunityPlaysStore playsStore;

  @override
  Widget build(BuildContext context) => PlayerStatisticsRow(
        leading: const CrownIcon(),
        title: sprintf(AppText.championFormat, [champion.user.name]),
        subtitle: formatWinsOutOf(champion.record),
        value: formatWinRate(champion.record),
        onTap: () => showChampionPlays(context, playsStore, champion),
      );
}

enum _CrownsSort { name, winRate, plays }

/// The crowns of a member.
class CrownsCard extends StatefulWidget {
  const CrownsCard({required this.crowns, required this.playsStore, super.key});

  final List<GameChampion> crowns;
  final CommunityPlaysStore playsStore;

  @override
  State<CrownsCard> createState() => _CrownsCardState();
}

class _CrownsCardState extends State<CrownsCard> {
  static const double _crownSize = 18;

  _CrownsSort _sort = _CrownsSort.name;

  @override
  Widget build(BuildContext context) => Observer(
        builder: (_) => StatisticsCard(
          title: AppText.championCrowns,
          count: widget.crowns.length,
          children: [
            Text(AppText.crownsHint, style: AppTheme.theme.textTheme.titleMedium),
            Wrap(
              spacing: Dimensions.standardSpacing,
              runSpacing: Dimensions.standardSpacing,
              children: [
                StatsFilterMenu<_CrownsSort>(
                  value: _sort,
                  label: _label(_sort),
                  options: {for (final sort in _CrownsSort.values) sort: _label(sort)},
                  onSelected: (sort) => setState(() => _sort = sort),
                ),
                const GamesLayoutMenu(),
              ],
            ),
            GamesBox(
              games: [
                for (final crown in _sortedCrowns())
                  GameEntry(
                    id: crown.gameName,
                    name: crown.gameName,
                    imageUrl: widget.playsStore.photoOf(crown.gameName),
                    badge: const CrownIcon(size: _crownSize),
                    details: formatWinsOutOf(crown.record),
                    value: formatWinRate(crown.record),
                    onTap: () => showChampionPlays(context, widget.playsStore, crown),
                  ),
              ],
            ),
          ],
        ),
      );

  /// They come sorted by name.
  List<GameChampion> _sortedCrowns() => switch (_sort) {
        _CrownsSort.name => widget.crowns,
        _CrownsSort.winRate =>
          widget.crowns.sortedBy<num>((crown) => -crown.record.winRate),
        _CrownsSort.plays => widget.crowns.sortedBy<num>((crown) => -crown.record.plays),
      };

  String _label(_CrownsSort sort) => switch (sort) {
        _CrownsSort.name => AppText.crownsSortName,
        _CrownsSort.winRate => AppText.crownsSortWinRate,
        _CrownsSort.plays => AppText.crownsSortPlays,
      };
}
