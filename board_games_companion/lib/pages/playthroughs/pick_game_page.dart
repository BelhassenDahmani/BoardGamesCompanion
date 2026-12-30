import 'package:flutter/material.dart';
import 'package:flutter_mobx/flutter_mobx.dart';

import '../../common/app_icons.dart';
import '../../common/app_text.dart';
import '../../common/app_theme.dart';
import '../../common/dimensions.dart';
import '../../extensions/date_time_extensions.dart';
import '../../extensions/string_extensions.dart';
import '../../models/hive/board_game_details.dart';
import '../../stores/board_games_store.dart';
import '../../stores/playthroughs_store.dart';
import '../../widgets/board_games/games_sliver.dart';
import '../../widgets/common/page_container.dart';
import '../../widgets/player_statistics/play_stats_filter_bar.dart';
import '../../widgets/player_statistics/player_statistics_row.dart';
import '../community/community_widgets.dart';

enum _Filter {
  all,
  mine,
  friends;

  String get label => switch (this) {
        _Filter.all => AppText.logGameFilterAll,
        _Filter.mine => AppText.logGameFilterMine,
        _Filter.friends => AppText.logGameFilterFriends,
      };
}

enum _Sort {
  recent,
  mostPlayed,
  name;

  String get label => switch (this) {
        _Sort.recent => AppText.logGameSortRecent,
        _Sort.mostPlayed => AppText.logGameSortMostPlayed,
        _Sort.name => AppText.logGameSortName,
      };
}

/// The first step of logging a play. Pops with the picked game.
class PickGamePage extends StatefulWidget {
  const PickGamePage({
    required this.boardGamesStore,
    required this.playthroughsStore,
    this.title,
    this.hiddenGameId,
    super.key,
  });

  static const String pageRoute = '/pickGame';

  final BoardGamesStore boardGamesStore;
  final PlaythroughsStore playthroughsStore;

  /// Asks for the game to log without one.
  final String? title;
  final String? hiddenGameId;

  @override
  State<PickGamePage> createState() => _PickGamePageState();
}

class _PickGamePageState extends State<PickGamePage> {
  static const int _maxNumberOfPlayers = 8;

  final _searchController = TextEditingController();
  _Filter _filter = _Filter.all;
  _Sort _sort = _Sort.recent;
  int _numberOfPlayers = 0;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(widget.title ?? AppText.logGamePickGame, style: AppTheme.titleTextStyle)),
        body: SafeArea(
          child: PageContainer(
            child: Observer(
              builder: (_) {
                final plays = <String, ({int count, DateTime last})>{};
                for (final play in widget.playthroughsStore.playthroughs) {
                  final others = plays[play.boardGameId];
                  plays[play.boardGameId] = (
                    count: (others?.count ?? 0) + 1,
                    last: others == null || play.startDate.isAfter(others.last)
                        ? play.startDate
                        : others.last,
                  );
                }
                final games = widget.boardGamesStore.allBoardGames
                    .where((game) => _isShown(game, isPlayed: plays.containsKey(game.id)))
                    .toList()
                  ..sort((game, other) => _compare(game, other, plays));
                return CustomScrollView(
                  slivers: [
                    SliverToBoxAdapter(child: _filters()),
                    if (games.isEmpty)
                      SliverToBoxAdapter(
                        child: Padding(
                          padding: EdgeInsets.all(Dimensions.doubleStandardSpacing),
                          child: Text(AppText.collectionsSearchNoResults),
                        ),
                      ),
                    GamesSliver(
                      maxDetailLines: 2,
                      games: [
                        for (final game in games)
                          GameEntry(
                            id: game.id,
                            name: game.name,
                            imageUrl: game.thumbnailUrl,
                            details: plays[game.id] == null
                                ? AppText.bggNeverPlayed
                                : '${formatPlays(plays[game.id]!.count)}\n'
                                    '${plays[game.id]!.last.toDaysAgo()}',
                            onTap: () => Navigator.pop(context, game),
                          ),
                      ],
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      );

  Widget _filters() => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SearchFilters(
            controller: _searchController,
            hintText: AppText.playerGamesSearchHint,
            icon: AppIcons.gameShelf,
            onChanged: (_) => setState(() {}),
            filters: CommunityFilters(
            children: [
              StatsFilterMenu<_Filter>(
                value: _filter,
                label: _filter.label,
                isActive: _filter != _Filter.all,
                options: {for (final filter in _Filter.values) filter: filter.label},
                onSelected: (filter) => setState(() => _filter = filter),
              ),
              StatsFilterMenu<int>(
                value: _numberOfPlayers,
                label: _playersLabel(_numberOfPlayers),
                isActive: _numberOfPlayers > 0,
                options: {
                  for (var count = 0; count <= _maxNumberOfPlayers; count++)
                    count: _playersLabel(count),
                },
                onSelected: (count) => setState(() => _numberOfPlayers = count),
              ),
              StatsFilterMenu<_Sort>(
                value: _sort,
                label: _sort.label,
                icon: AppIcons.sort,
                options: {for (final sort in _Sort.values) sort: sort.label},
                onSelected: (sort) => setState(() => _sort = sort),
              ),
              const GamesLayoutMenu(),
            ],
          ),
          ),
        ],
      );

  bool _isShown(BoardGameDetails game, {required bool isPlayed}) =>
      switch (_filter) {
        _Filter.all => isPlayed || game.isInAnyCollection,
        _Filter.mine => game.isOwned ?? false,
        _Filter.friends => game.isFriends ?? false,
      } &&
      game.id != widget.hiddenGameId &&
      // An expansion is played with its base game, but whoever looks for one finds it
      (!(game.isExpansion ?? false) || _searchController.text.trim().isNotEmpty) &&
      (_numberOfPlayers == 0 ||
          ((game.minPlayers ?? 0) <= _numberOfPlayers &&
              (game.maxPlayers ?? 0) >= _numberOfPlayers)) &&
      matchesSearchQuery(game.name, _searchController.text);

  int _compare(
    BoardGameDetails game,
    BoardGameDetails other,
    Map<String, ({int count, DateTime last})> plays,
  ) {
    final never = DateTime(0);
    final comparison = switch (_sort) {
      _Sort.recent =>
        (plays[other.id]?.last ?? never).compareTo(plays[game.id]?.last ?? never),
      _Sort.mostPlayed =>
        (plays[other.id]?.count ?? 0).compareTo(plays[game.id]?.count ?? 0),
      _Sort.name => 0,
    };
    return comparison != 0
        ? comparison
        : game.name.toLowerCase().compareTo(other.name.toLowerCase());
  }

  String _playersLabel(int count) => count == 0
      ? AppText.communityAnyPlayers
      : AppText.playStatsFilterPlayersTextFormat.replaceFirst('%s', '$count');
}
