import 'package:flutter/material.dart';
import 'package:sprintf/sprintf.dart';

import '../../common/app_colors.dart';
import '../../common/app_styles.dart';
import '../../common/app_text.dart';
import '../../common/app_theme.dart';
import '../../common/dimensions.dart';
import '../../models/games_layout.dart';
import '../player_statistics/play_stats_filter_bar.dart';
import '../player_statistics/player_statistics_row.dart';
import '../player_statistics/statistics_card.dart';
import 'board_game_tile.dart';

@immutable
class GameEntry {
  const GameEntry({
    required this.id,
    required this.name,
    required this.imageUrl,
    this.details,
    this.footer,
    this.value = '',
    this.badge,
    this.hasBadgeBox = true,
    this.numberOfExpansions = 0,
    this.rank,
    this.onTap,
    this.onLongPress,
  });

  final String id;
  final String name;
  final String? imageUrl;
  final String? details;

  /// Shown below everything else.
  final Widget? footer;
  final String value;

  /// Shown in the corner of the photo.
  final Widget? badge;

  /// Whether the badge needs something dark behind it.
  final bool hasBadgeBox;

  /// Shown in the other corner, for games without a [rank].
  final int numberOfExpansions;

  String get _expansionsLabel =>
      sprintf(AppText.expansionsBadgeFormat, [numberOfExpansions]);

  /// On BGG, shown for the best games only.
  final int? rank;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
}

/// Lets the user choose between photos and plain rows.
class GamesLayoutMenu extends StatelessWidget {
  const GamesLayoutMenu({super.key});

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<GamesLayout>(
        valueListenable: gamesLayout,
        builder: (_, layout, __) => StatsFilterMenu<GamesLayout>(
          value: layout,
          label: _label(layout),
          options: {for (final option in GamesLayout.values) option: _label(option)},
          onSelected: (option) => gamesLayout.value = option,
        ),
      );

  String _label(GamesLayout layout) => switch (layout) {
        GamesLayout.photos => AppText.gamesLayoutPhotos,
        GamesLayout.smallPhotos => AppText.gamesLayoutSmallPhotos,
        GamesLayout.list => AppText.gamesLayoutList,
      };
}

/// Shows games the way the user has chosen with the [GamesLayoutMenu].
class GamesSliver extends StatelessWidget {
  const GamesSliver({
    required this.games,
    this.maxDetailLines = 3,
    this.footerHeight = 0,
    super.key,
  });

  final List<GameEntry> games;

  /// How much of the details fits under a photo.
  final int maxDetailLines;

  /// The room for [GameEntry.footer] under a photo.
  final double footerHeight;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<GamesLayout>(
        valueListenable: gamesLayout,
        builder: (_, layout, __) => SliverPadding(
          padding: const EdgeInsets.all(Dimensions.standardSpacing),
          sliver: layout == GamesLayout.photos
              ? _GamesGrid(
                  games: games,
                  maxDetailLines: maxDetailLines,
                  footerHeight: footerHeight,
                )
              : SliverList.builder(
                  itemCount: games.length,
                  itemBuilder: (_, index) => GestureDetector(
                    onLongPress: games[index].onLongPress,
                    child: PlayerStatisticsRow(
                    leading: layout == GamesLayout.smallPhotos
                        ? _withBadge(
                            games[index],
                            GamePhoto(id: games[index].id, imageUrl: games[index].imageUrl),
                          )
                        : games[index].badge,
                    title: layout == GamesLayout.list && games[index].numberOfExpansions > 0
                        ? '${games[index].name} (${games[index]._expansionsLabel})'
                        : games[index].name,
                    subtitle: games[index].details,
                    footer: games[index].footer,
                    value: games[index].value,
                    onTap: games[index].onTap,
                  ),
                  ),
                ),
        ),
      );
}

Widget _withBadge(GameEntry game, Widget photo) => game.badge == null &&
        game.numberOfExpansions == 0
    ? photo
    : Stack(
        fit: StackFit.passthrough,
        children: [
          photo,
          if (game.badge != null)
            Positioned(
              top: Dimensions.halfStandardSpacing,
              // The rank is on the right
              left: Dimensions.halfStandardSpacing,
              child: IgnorePointer(
                child: game.hasBadgeBox ? _badgeBox(game.badge!) : game.badge,
              ),
            ),
          if (game.numberOfExpansions > 0)
            Positioned(
              top: Dimensions.halfStandardSpacing,
              right: Dimensions.halfStandardSpacing,
              child: IgnorePointer(
                child: _badgeBox(
                  Text(
                    game._expansionsLabel,
                    style: const TextStyle(
                      color: AppColors.accentColor,
                      fontSize: Dimensions.smallFontSize,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),
            ),
        ],
      );

/// Something dark behind the [badge], as photos have all colours.
Widget _badgeBox(Widget badge) => DecoratedBox(
      decoration: BoxDecoration(
        color: AppColors.primaryColor.withValues(alpha: 0.8),
        borderRadius: BorderRadius.circular(AppStyles.defaultCornerRadius),
      ),
      child: Padding(
        padding: const EdgeInsets.all(Dimensions.halfStandardSpacing),
        child: badge,
      ),
    );

/// The same as [GamesSliver] for a few games inside of a card.
class GamesBox extends StatelessWidget {
  const GamesBox({required this.games, this.maxDetailLines = 1, super.key});

  final List<GameEntry> games;
  final int maxDetailLines;

  @override
  Widget build(BuildContext context) => CustomScrollView(
        shrinkWrap: true,
        primary: false,
        physics: const NeverScrollableScrollPhysics(),
        slivers: [GamesSliver(games: games, maxDetailLines: maxDetailLines)],
      );
}

/// The title of a group of games, followed by the games.
List<Widget> gamesSection(String title, List<GameEntry> games) => [
      if (games.isNotEmpty) ...[
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(
            Dimensions.standardSpacing,
            Dimensions.doubleStandardSpacing,
            Dimensions.standardSpacing,
            0,
          ),
          sliver: SliverToBoxAdapter(child: StatisticsTitle(title: title, count: games.length)),
        ),
        GamesSliver(games: games),
      ],
    ];

class GamePhoto extends StatelessWidget {
  const GamePhoto({
    required this.id,
    required this.imageUrl,
    this.size = 56,
    super.key,
  });

  final String id;
  final String? imageUrl;
  final double size;

  @override
  Widget build(BuildContext context) => SizedBox.square(
        dimension: size,
        child: IgnorePointer(
          child: HeroMode(enabled: false, child: BoardGameTile(id: id, imageUrl: imageUrl ?? '')),
        ),
      );
}

class _GamesGrid extends StatelessWidget {
  const _GamesGrid({
    required this.games,
    required this.maxDetailLines,
    required this.footerHeight,
  });

  static const double _lineHeight = 1.3;

  final List<GameEntry> games;
  final int maxDetailLines;
  final double footerHeight;

  @override
  Widget build(BuildContext context) {
    final hasValues = games.any((game) => game.value.isNotEmpty);
    final hasDetails = games.any((game) => game.details?.isNotEmpty ?? false);
    final numberOfLines = (hasValues ? 1 : 0) + (hasDetails ? maxDetailLines : 0);
    final textHeight = (MediaQuery.textScalerOf(context).scale(Dimensions.smallFontSize) *
            _lineHeight *
            numberOfLines)
        .ceilToDouble();

    return SliverLayoutBuilder(
      builder: (_, constraints) {
        const spacing = Dimensions.standardSpacing;
        const maxWidth = Dimensions.boardGameItemCollectionImageWidth;
        final numberOfColumns =
            (constraints.crossAxisExtent / (maxWidth + spacing)).ceil().clamp(1, 100);
        final width =
            (constraints.crossAxisExtent - spacing * (numberOfColumns - 1)) / numberOfColumns;
        return SliverGrid.builder(
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: numberOfColumns,
            crossAxisSpacing: spacing,
            mainAxisSpacing: spacing,
            mainAxisExtent: width + textHeight + footerHeight,
          ),
          itemCount: games.length,
          itemBuilder: (_, index) => _tile(games[index], width, hasValues: hasValues),
        );
      },
    );
  }

  Widget _tile(GameEntry game, double width, {required bool hasValues}) {
    final onTap = game.onTap;
    return GestureDetector(
      onTap: onTap,
      onLongPress: game.onLongPress,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            height: width,
            child: _withBadge(
              game,
              HeroMode(
                enabled: false,
                child: BoardGameTile(
                  id: game.id,
                  name: game.name,
                  imageUrl: game.imageUrl ?? '',
                  rank: game.rank,
                  elevation: AppStyles.defaultElevation,
                  onTap: onTap == null ? null : () async => onTap(),
                ),
              ),
            ),
          ),
          if (hasValues) _text(game.value, 1, AppColors.accentColorLight),
          if (game.details?.isNotEmpty ?? false)
            Expanded(child: _text(game.details!, maxDetailLines, AppColors.secondaryTextColor)),
          if (game.footer != null) SizedBox(height: footerHeight, child: game.footer),
        ],
      ),
    );
  }

  Widget _text(String text, int maxLines, Color color) => Text(
        text,
        maxLines: maxLines,
        overflow: TextOverflow.ellipsis,
        textAlign: TextAlign.center,
        style: AppTheme.theme.textTheme.titleMedium?.copyWith(color: color, height: _lineHeight),
      );
}
