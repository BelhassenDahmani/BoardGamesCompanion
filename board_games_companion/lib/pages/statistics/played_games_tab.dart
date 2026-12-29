import 'package:collection/collection.dart';
import 'package:flutter/material.dart';
import 'package:flutter_mobx/flutter_mobx.dart';
import 'package:sprintf/sprintf.dart';

import '../../common/app_icons.dart';
import '../../common/app_text.dart';
import '../../common/app_theme.dart';
import '../../common/dimensions.dart';
import '../../extensions/date_time_extensions.dart';
import '../../extensions/int_extensions.dart';
import '../../extensions/string_extensions.dart';
import '../../models/navigation/playthroughs_page_arguments.dart';
import '../../models/play_stats_filter.dart';
import '../../widgets/board_games/games_sliver.dart';
import '../../widgets/common/bgc_search_field.dart';
import '../../widgets/common/coop_icon.dart';
import '../../widgets/player_statistics/play_stats_filter_bar.dart';
import '../../widgets/player_statistics/player_statistics_row.dart';
import '../player_statistics/player_statistics_view_model.dart';
import '../playthroughs/playthroughs_page.dart';

enum _Sort { mostPlayed, leastPlayed, lastPlayed, playtime, name }

/// Every game that was played, whoever took part. Leads to the statistics of the game itself.
class PlayedGamesTab extends StatefulWidget {
  const PlayedGamesTab({required this.viewModel, super.key});

  final PlayerStatisticsViewModel viewModel;

  @override
  State<PlayedGamesTab> createState() => _PlayedGamesTabState();
}

class _PlayedGamesTabState extends State<PlayedGamesTab> {
  final _searchController = TextEditingController();
  PlayStatsFilter _filter = const PlayStatsFilter();
  _Sort _sort = _Sort.mostPlayed;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Observer(
        builder: (context) {
          final games = _games();
          return CustomScrollView(
            slivers: [
              SliverToBoxAdapter(
                child: BgcSearchField(
                  controller: _searchController,
                  hintText: AppText.playerGamesSearchHint,
                  onChanged: (_) => setState(() {}),
                ),
              ),
              SliverToBoxAdapter(
                child: PlayStatsFilterBar(
                  filter: _filter,
                  playedGames: const [],
                  firstYear: widget.viewModel.firstYear,
                  hasGameFilter: false,
                  onChanged: (filter) => setState(() => _filter = filter),
                  additionalFilters: [
                    StatsFilterMenu<_Sort>(
                      value: _sort,
                      label: _sortLabel(_sort),
                      icon: AppIcons.sort,
                      options: {for (final sort in _Sort.values) sort: _sortLabel(sort)},
                      onSelected: (sort) => setState(() => _sort = sort),
                    ),
                    const GamesLayoutMenu(),
                  ],
                ),
              ),
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: Dimensions.standardSpacing),
                  child: Text(
                    games.isEmpty ? AppText.playStatsNoResults : AppText.statisticsByGameHint,
                    style: AppTheme.theme.textTheme.titleMedium,
                  ),
                ),
              ),
              GamesSliver(games: [for (final game in games) _entry(context, game)]),
            ],
          );
        },
      );

  List<PlayedGame> _games() {
    final games = widget.viewModel
        .gamesOfEveryone(_filter)
        .where((game) => matchesSearchQuery(game.boardGame.name, _searchController.text))
        .sortedBy((game) => game.boardGame.name.toLowerCase());
    switch (_sort) {
      case _Sort.mostPlayed:
        mergeSort(games, compare: (game, other) => other.plays.compareTo(game.plays));
      case _Sort.leastPlayed:
        mergeSort(games, compare: (game, other) => game.plays.compareTo(other.plays));
      case _Sort.lastPlayed:
        mergeSort(
          games,
          compare: (game, other) => other.lastTimePlayed.compareTo(game.lastTimePlayed),
        );
      case _Sort.playtime:
        mergeSort(
          games,
          compare: (game, other) => other.playtimeInSeconds.compareTo(game.playtimeInSeconds),
        );
      case _Sort.name:
        break;
    }

    return games;
  }

  GameEntry _entry(BuildContext context, PlayedGame game) => GameEntry(
        id: game.boardGame.id,
        name: game.boardGame.name,
        imageUrl: game.boardGame.thumbnailUrl,
        badge: isCoopGame(game.boardGame) ? const CoopIcon() : null,
        value: formatPlays(game.plays),
        details: sprintf(AppText.statisticsLastPlayedFormat, [
          game.playtimeInSeconds.toPlaytimeDuration(showSeconds: false),
          game.lastTimePlayed.toDaysAgo().toLowerCase(),
        ]),
        onTap: () => Navigator.pushNamed(
          context,
          PlaythroughsPage.pageRoute,
          arguments: PlaythroughsPageArguments(
            boardGameDetails: game.boardGame,
            boardGameImageHeroId: game.boardGame.id,
          ),
        ),
      );

  String _sortLabel(_Sort sort) => switch (sort) {
        _Sort.mostPlayed => AppText.playerGamesSortByPlays,
        _Sort.leastPlayed => AppText.suggestionsSortLeastPlayed,
        _Sort.lastPlayed => AppText.playersComparisonLastPlayed,
        _Sort.playtime => AppText.playersRankingPlaytime,
        _Sort.name => AppText.playerGamesSortByName,
      };
}
