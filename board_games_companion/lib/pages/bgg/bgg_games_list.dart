import 'package:collection/collection.dart';
import 'package:flutter/material.dart';
import 'package:flutter_mobx/flutter_mobx.dart';
import 'package:sprintf/sprintf.dart';

import '../../common/app_icons.dart';
import '../../common/app_text.dart';
import '../../common/app_theme.dart';
import '../../common/constants.dart';
import '../../common/dimensions.dart';
import '../../extensions/int_extensions.dart';
import '../../extensions/string_extensions.dart';
import '../../models/bgg/ranked_game.dart';
import '../../models/games_layout.dart';
import '../../models/play_stats_filter.dart';
import '../../stores/board_games_store.dart';
import '../../stores/playthroughs_store.dart';
import '../../utilities/game_suggester.dart';
import '../../utilities/launcher_helper.dart';
import '../../widgets/board_games/games_sliver.dart';
import '../../widgets/common/app_icon.dart';
import '../../widgets/common/bgc_search_field.dart';
import '../../widgets/common/coop_icon.dart';
import '../../widgets/player_statistics/play_stats_filter_bar.dart';

enum _Owned { all, mine, notMine, played, neverPlayed }

enum _Sort { rank, bestRated, newest, shortest, simplest, mostComplex, name }

/// Games from BGG that can be searched, filtered and sorted.
class BggGamesList extends StatefulWidget {
  const BggGamesList({
    required this.games,
    required this.boardGamesStore,
    required this.playthroughsStore,
    required this.onRefresh,
    required this.onGameTap,
    required this.header,
    super.key,
  });

  /// In the order of BGG.
  final List<RankedGame> games;
  final BoardGamesStore boardGamesStore;
  final PlaythroughsStore playthroughsStore;
  final Future<void> Function() onRefresh;
  final ValueChanged<RankedGame> onGameTap;
  final Widget header;

  @override
  State<BggGamesList> createState() => _BggGamesListState();
}

class _BggGamesListState extends State<BggGamesList> {
  static const int _maxPlayers = 8;
  static const double _badgeSize = 18;
  static const List<int> _timeLimitsInMinutes = [30, 45, 60, 90, 120, 180, 240];

  final _searchController = TextEditingController();
  _Owned _owned = _Owned.all;
  _Sort _sort = _Sort.rank;
  PlayType _playType = PlayType.all;
  GameComplexity _complexity = GameComplexity.any;

  /// Zero for any.
  int _players = 0;
  int _maxMinutes = 0;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Observer(
        builder: (context) {
          final boardGames = widget.boardGamesStore.allBoardGamesMap;
          final myIds = {
            for (final game in widget.games)
              if (boardGames[game.id]?.isOwned ?? false) game.id,
          };
          final playedIds = widget.playthroughsStore.finishedPlaythroughs
              .map((playthrough) => playthrough.boardGameId)
              .toSet();
          final games = _sorted(
            widget.games.where((game) => _matches(game, myIds, playedIds)).toList(),
          );
          return RefreshIndicator(
            onRefresh: widget.onRefresh,
            child: ValueListenableBuilder<GamesLayout>(
              valueListenable: gamesLayout,
              builder: (_, layout, __) => CustomScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                slivers: [
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.all(Dimensions.standardSpacing),
                      child: widget.header,
                    ),
                  ),
                  SliverToBoxAdapter(
                    child: BgcSearchField(
                      controller: _searchController,
                      hintText: AppText.playerGamesSearchHint,
                      onChanged: (_) => setState(() {}),
                    ),
                  ),
                  SliverToBoxAdapter(child: _filters()),
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.all(Dimensions.standardSpacing),
                      child: Text(
                        games.isEmpty && widget.games.isNotEmpty
                            ? AppText.bggNoGames
                            : sprintf(AppText.bggCountFormat, [
                                games.length,
                                games.where((game) => myIds.contains(game.id)).length,
                                games.where((game) => playedIds.contains(game.id)).length,
                              ]),
                        style: AppTheme.theme.textTheme.titleMedium,
                      ),
                    ),
                  ),
                  GamesSliver(
                    maxDetailLines: 4,
                    games: [
                      for (final game in games)
                        _entry(game, layout, isMine: myIds.contains(game.id)),
                    ],
                  ),
                  SliverToBoxAdapter(
                    child: TextButton(
                      onPressed: () =>
                          LauncherHelper.launchUri(context, Constants.boardGameGeekBaseUrl),
                      child: Text(
                        AppText.bggPoweredBy,
                        style: AppTheme.theme.textTheme.titleMedium,
                      ),
                    ),
                  ),
                  const SliverToBoxAdapter(
                    child: SizedBox(height: Dimensions.bottomTabTopHeight),
                  ),
                ],
              ),
            ),
          );
        },
      );

  Widget _filters() => Padding(
        padding: const EdgeInsets.symmetric(horizontal: Dimensions.standardSpacing),
        child: Wrap(
          spacing: Dimensions.standardSpacing,
          runSpacing: Dimensions.standardSpacing,
          children: [
            const GamesLayoutMenu(),
            StatsFilterMenu<_Sort>(
              value: _sort,
              label: _sortLabel(_sort),
              icon: AppIcons.sort,
              options: {for (final sort in _Sort.values) sort: _sortLabel(sort)},
              onSelected: (sort) => setState(() => _sort = sort),
            ),
            StatsFilterMenu<_Owned>(
              value: _owned,
              label: _ownedLabel(_owned),
              isActive: _owned != _Owned.all,
              options: {for (final owned in _Owned.values) owned: _ownedLabel(owned)},
              onSelected: (owned) => setState(() => _owned = owned),
            ),
            StatsFilterMenu<int>(
              value: _players,
              label: _playersLabel(_players),
              isActive: _players > 0,
              options: {
                for (var players = 0; players <= _maxPlayers; players++)
                  players: _playersLabel(players),
              },
              onSelected: (players) => setState(() => _players = players),
            ),
            StatsFilterMenu<int>(
              value: _maxMinutes,
              label: _timeLabel(_maxMinutes),
              isActive: _maxMinutes > 0,
              options: {
                for (final minutes in [0, ..._timeLimitsInMinutes]) minutes: _timeLabel(minutes),
              },
              onSelected: (minutes) => setState(() => _maxMinutes = minutes),
            ),
            StatsFilterMenu<PlayType>(
              value: _playType,
              label: _playTypeLabel(_playType),
              isActive: _playType != PlayType.all,
              options: {for (final type in PlayType.values) type: _playTypeLabel(type)},
              onSelected: (type) => setState(() => _playType = type),
            ),
            StatsFilterMenu<GameComplexity>(
              value: _complexity,
              label: _complexityLabel(_complexity),
              isActive: _complexity != GameComplexity.any,
              options: {
                for (final complexity in GameComplexity.values)
                  complexity: _complexityLabel(complexity),
              },
              onSelected: (complexity) => setState(() => _complexity = complexity),
            ),
            if (_hasFilters)
              InkWell(
                onTap: () => setState(() {
                  _owned = _Owned.all;
                  _players = 0;
                  _maxMinutes = 0;
                  _playType = PlayType.all;
                  _complexity = GameComplexity.any;
                }),
                child: const StatsFilterChip(
                  label: AppText.playStatsFilterClear,
                  icon: AppIcons.close,
                ),
              ),
          ],
        ),
      );

  bool get _hasFilters =>
      _owned != _Owned.all ||
      _players > 0 ||
      _maxMinutes > 0 ||
      _playType != PlayType.all ||
      _complexity != GameComplexity.any;

  /// Games that BGG hasn't described yet can't be known to match.
  bool _matches(RankedGame game, Set<String> myIds, Set<String> playedIds) {
    final minPlayers = game.minPlayers ?? game.maxPlayers;
    final maxPlayers = game.maxPlayers ?? game.minPlayers;
    final minutes = game.maxMinutes ?? game.minMinutes;
    return matchesSearchQuery(game.name, _searchController.text) &&
        switch (_owned) {
          _Owned.all => true,
          _Owned.mine => myIds.contains(game.id),
          _Owned.notMine => !myIds.contains(game.id),
          _Owned.played => playedIds.contains(game.id),
          _Owned.neverPlayed => !playedIds.contains(game.id),
        } &&
        (_players == 0 ||
            (minPlayers != null && minPlayers <= _players && maxPlayers! >= _players)) &&
        (_maxMinutes == 0 || (minutes != null && minutes <= _maxMinutes)) &&
        switch (_playType) {
          PlayType.all => true,
          PlayType.coop => game.isCoop ?? false,
          PlayType.competitive => !(game.isCoop ?? true),
        } &&
        matchesComplexity(game.weight, _complexity);
  }

  /// Unknown values go last, and the order of BGG decides between equals.
  List<RankedGame> _sorted(List<RankedGame> games) {
    num last(num? value) => value ?? double.infinity;
    return switch (_sort) {
      _Sort.rank => games,
      _Sort.bestRated => games.sortedBy<num>((game) => -(game.rating ?? 0)),
      _Sort.newest => games.sortedBy<num>((game) => -(game.year ?? 0)),
      _Sort.shortest => games.sortedBy<num>((game) => last(game.maxMinutes ?? game.minMinutes)),
      _Sort.simplest => games.sortedBy<num>((game) => last(game.weight)),
      _Sort.mostComplex => games.sortedBy<num>((game) => -(game.weight ?? 0)),
      _Sort.name => games.sortedBy((game) => game.name.toLowerCase()),
    };
  }

  GameEntry _entry(RankedGame game, GamesLayout layout, {required bool isMine}) {
    final isCoop = game.isCoop ?? false;
    return GameEntry(
      id: game.id,
      name: game.name,
      imageUrl: game.thumbnailUrl,
      rank: game.rank,
      // The photos have it on a ribbon
      value: layout == GamesLayout.photos || game.rank == null ? '' : '#${game.rank}',
      badge: !isCoop && !isMine
          ? null
          : Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (isMine) const AppIcon(AppIcons.gameShelf, size: _badgeSize),
                if (isCoop) const CoopIcon(),
              ],
            ),
      details: _describe(game),
      onTap: () => widget.onGameTap(game),
    );
  }

  String _describe(RankedGame game) {
    String range(int? min, int? max) =>
        min == null || max == null || min == max ? '${max ?? min}' : '$min-$max';
    final minutes = game.maxMinutes ?? game.minMinutes;
    return [
      if (game.year != null) '${game.year}',
      if (game.rating != null) '${game.rating!.toStringAsFixed(1)}/10',
      if (game.minPlayers != null || game.maxPlayers != null)
        sprintf(
          AppText.playStatsFilterPlayersTextFormat,
          [range(game.minPlayers, game.maxPlayers)],
        ),
      if (minutes != null) _formatMinutes(minutes),
    ].join(', ');
  }

  String _formatMinutes(int minutes) =>
      (minutes * Duration.secondsPerMinute).toPlaytimeDuration(showSeconds: false);

  String _timeLabel(int minutes) => minutes == 0
      ? AppText.suggestionsAnyTime
      : sprintf(AppText.suggestionsMaxTimeFormat, [_formatMinutes(minutes)]);

  String _playersLabel(int players) => switch (players) {
        0 => AppText.playStatsFilterPlayersAll,
        1 => AppText.playStatsFilterPlayersSolo,
        _ => sprintf(AppText.playStatsFilterPlayersFormat, [players]),
      };

  String _playTypeLabel(PlayType type) => switch (type) {
        PlayType.all => AppText.playStatsFilterTypeAll,
        PlayType.competitive => AppText.playStatsFilterTypeCompetitive,
        PlayType.coop => AppText.playStatsFilterTypeCoop,
      };

  String _complexityLabel(GameComplexity complexity) => switch (complexity) {
        GameComplexity.any => AppText.suggestionsAnyComplexity,
        GameComplexity.light => AppText.suggestionsLight,
        GameComplexity.medium => AppText.suggestionsMedium,
        GameComplexity.heavy => AppText.suggestionsHeavy,
      };

  String _ownedLabel(_Owned owned) => switch (owned) {
        _Owned.all => AppText.bggAllGames,
        _Owned.mine => AppText.bggMine,
        _Owned.notMine => AppText.bggNotMine,
        _Owned.played => AppText.bggPlayed,
        _Owned.neverPlayed => AppText.bggNeverPlayed,
      };

  String _sortLabel(_Sort sort) => switch (sort) {
        _Sort.rank => AppText.bggSortRank,
        _Sort.bestRated => AppText.suggestionsSortBestRated,
        _Sort.newest => AppText.bggSortNewest,
        _Sort.shortest => AppText.suggestionsSortShortest,
        _Sort.simplest => AppText.bggSortLightest,
        _Sort.mostComplex => AppText.bggSortHeaviest,
        _Sort.name => AppText.playerGamesSortByName,
      };
}
