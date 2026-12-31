import 'package:fimber/fimber.dart';
import 'package:flutter/material.dart';
import 'package:flutter_mobx/flutter_mobx.dart';
import 'package:sprintf/sprintf.dart';

import '../../common/app_icons.dart';
import '../../common/app_text.dart';
import '../../common/app_theme.dart';
import '../../common/dimensions.dart';
import '../../extensions/date_time_extensions.dart';
import '../../extensions/string_extensions.dart';
import '../../models/community/community_models.dart';
import '../../models/hive/board_game_details.dart';
import '../../stores/board_games_store.dart';
import '../../stores/community_plays_store.dart';
import '../../stores/community_store.dart';
import '../../stores/playthroughs_store.dart';
import '../../widgets/board_games/games_sliver.dart';
import '../../widgets/common/page_container.dart';
import '../../widgets/player_statistics/play_stats_filter_bar.dart';
import '../../widgets/player_statistics/player_statistics_row.dart';
import '../community/community_widgets.dart';

enum _Filter {
  all,
  mine,
  friends,
  community;

  String get label => switch (this) {
        _Filter.all => AppText.logGameFilterAll,
        _Filter.mine => AppText.logGameFilterMine,
        _Filter.friends => AppText.logGameFilterFriends,
        _Filter.community => AppText.logGameFilterCommunity,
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
    this.communityStore,
    this.communityPlaysStore,
    this.title,
    this.hiddenGameId,
    super.key,
  });

  static const String pageRoute = '/pickGame';

  final BoardGamesStore boardGamesStore;
  final PlaythroughsStore playthroughsStore;

  /// Set to offer the games of the communities as well.
  final CommunityStore? communityStore;
  final CommunityPlaysStore? communityPlaysStore;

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
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    _loadCommunities();
  }

  /// The games of the others are only known once a community has been opened.
  Future<void> _loadCommunities() async {
    final store = widget.communityStore;
    final missing = [
      for (final community in store?.communities ?? const <Community>[])
        if (store!.details(community.id) == null) community.id,
    ];
    if (missing.isEmpty) {
      return;
    }

    setState(() => _isLoading = true);
    for (final id in missing) {
      try {
        await store!.loadCommunity(id);
      } catch (e) {
        // Without a connection the games of this phone are still there
        Fimber.d('No games of the community: $e');
      }
    }
    if (mounted) {
      setState(() => _isLoading = false);
    }
  }

  /// By name, as the ones created by hand have another id on every phone.
  Map<String, CommunityGame> _communityGames() {
    final games = <String, CommunityGame>{};
    final store = widget.communityStore;
    for (final community in store?.communities ?? const <Community>[]) {
      for (final game in store!.details(community.id)?.games ?? const <CommunityGame>[]) {
        final name = normalizeName(game.name);
        final other = games[name];
        games[name] = other == null
            ? game
            : CommunityGame(
                id: other.id,
                name: other.name,
                owners: {...other.owners, ...game.owners}.toList(),
                minPlayers: other.minPlayers ?? game.minPlayers,
                maxPlayers: other.maxPlayers ?? game.maxPlayers,
                minutes: other.minutes ?? game.minutes,
                isExpansion: other.isExpansion,
                imageUrl: other.imageUrl ?? game.imageUrl,
                ids: {...other.ids, ...game.ids},
                baseGameIds: {...other.baseGameIds, ...game.baseGameIds},
              );
      }
    }
    return games;
  }

  Future<void> _pickCommunityGame(CommunityGame game) async {
    final navigator = Navigator.of(context);
    final boardGame = await widget.communityPlaysStore!.gameToPlay(game);
    if (mounted) {
      navigator.pop(boardGame);
    }
  }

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
                final communityGames = _communityGames();
                final games = widget.boardGamesStore.allBoardGames
                    .where((game) => _isShown(
                          game,
                          isPlayed: plays.containsKey(game.id),
                          isInCommunity: communityGames.containsKey(normalizeName(game.name)),
                        ))
                    .toList()
                  ..sort((game, other) => _compare(game, other, plays));
                final knownNames = {for (final game in games) normalizeName(game.name)};
                final otherGames = [
                  for (final MapEntry(key: name, value: game) in communityGames.entries)
                    if (!knownNames.contains(name) && _isCommunityGameShown(game)) game,
                ]..sort((game, other) =>
                    normalizeName(game.name).compareTo(normalizeName(other.name)));
                return CustomScrollView(
                  slivers: [
                    SliverToBoxAdapter(child: _filters()),
                    if (_isLoading) const SliverToBoxAdapter(child: LinearProgressIndicator()),
                    if (games.isEmpty && otherGames.isEmpty && !_isLoading)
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
                        for (final game in otherGames)
                          GameEntry(
                            id: game.id,
                            name: game.name,
                            imageUrl: game.imageUrl,
                            details: sprintf(AppText.logGameOwnersFormat, [
                              game.owners.map((owner) => owner.name).join(', '),
                            ]),
                            onTap: () => _pickCommunityGame(game),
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
                // The community has a button of its own
                value: _filter == _Filter.community ? _Filter.all : _filter,
                label: (_filter == _Filter.community ? _Filter.all : _filter).label,
                isActive: _filter != _Filter.all && _filter != _Filter.community,
                options: {
                  for (final filter in _Filter.values)
                    if (filter != _Filter.community) filter: filter.label,
                },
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
          // Always there, nobody would look for it behind the filters
          if (widget.communityStore?.communities.isNotEmpty ?? false)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: Dimensions.standardSpacing),
              child: Align(
                alignment: Alignment.centerLeft,
                child: CommunityToggle(
                  label: AppText.logGameFilterCommunity,
                  isActive: _filter == _Filter.community,
                  onChanged: (isActive) => setState(
                    () => _filter = isActive ? _Filter.community : _Filter.all,
                  ),
                ),
              ),
            ),
        ],
      );

  /// They would hide the games of the user, so they are only there when asked for.
  bool _isCommunityGameShown(CommunityGame game) =>
      (_filter == _Filter.community ||
          (_filter == _Filter.all && _searchController.text.trim().isNotEmpty)) &&
      (!game.isExpansion || _searchController.text.trim().isNotEmpty) &&
      (_numberOfPlayers == 0 || game.isFor(_numberOfPlayers)) &&
      matchesSearchQuery(
        '${game.name} ${game.owners.map((owner) => owner.name).join(' ')}',
        _searchController.text,
      );

  bool _isShown(
    BoardGameDetails game, {
    required bool isPlayed,
    required bool isInCommunity,
  }) =>
      switch (_filter) {
        _Filter.all => isPlayed || game.isInAnyCollection,
        _Filter.mine => game.isOwned ?? false,
        _Filter.friends => game.isFriends ?? false,
        _Filter.community => isInCommunity,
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
