import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_mobx/flutter_mobx.dart';
import 'package:sprintf/sprintf.dart';

import '../../common/app_colors.dart';
import '../../common/app_icons.dart';
import '../../common/app_text.dart';
import '../../common/app_theme.dart';
import '../../common/dimensions.dart';
import '../../extensions/string_extensions.dart';
import '../../injectable.dart';
import '../../models/community/community_models.dart';
import '../../models/expansions_visibility.dart';
import '../../models/hive/player.dart';
import '../../models/navigation/board_game_details_page_arguments.dart';
import '../../models/navigation/playthroughs_page_arguments.dart';
import '../../stores/board_games_store.dart';
import '../../stores/game_owners_store.dart';
import '../../widgets/board_games/games_sliver.dart';
import '../../widgets/common/app_icon.dart';
import '../../widgets/player_statistics/play_stats_filter_bar.dart';
import '../board_game_details/board_game_details_page.dart';
import '../community/community_widgets.dart';
import '../playthroughs/playthroughs_page.dart';
import 'collections_page.dart';

enum _Filter {
  all,
  common,
  onlyTheirs;

  String get label => switch (this) {
        _Filter.all => AppText.collectionAll,
        _Filter.common => AppText.collectionCommon,
        _Filter.onlyTheirs => AppText.collectionOnlyTheirs,
      };
}

enum _Sort {
  name,
  players,
  shortest,
  longest;

  String get label => switch (this) {
        _Sort.name => AppText.collectionSortName,
        _Sort.players => AppText.collectionSortPlayers,
        _Sort.shortest => AppText.collectionSortShortest,
        _Sort.longest => AppText.collectionSortLongest,
      };
}

/// The games of a friend, and which of them the user has too.
class FriendCollectionTab extends StatefulWidget {
  const FriendCollectionTab.ofPlayer(Player this.player, {super.key}) : user = null;
  const FriendCollectionTab.ofUser(CommunityUser this.user, {super.key}) : player = null;

  final Player? player;
  final CommunityUser? user;

  @override
  State<FriendCollectionTab> createState() => _FriendCollectionTabState();
}

class _FriendCollectionTabState extends State<FriendCollectionTab> {
  static const int _maxNumberOfPlayers = 8;
  static const double _iconSize = 18;

  final GameOwnersStore _ownersStore = getIt<GameOwnersStore>();
  final BoardGamesStore _boardGamesStore = getIt<BoardGamesStore>();
  final _searchController = TextEditingController();
  _Filter _filter = _Filter.all;
  _Sort _sort = _Sort.name;
  int _numberOfPlayers = 0;

  @override
  void initState() {
    super.initState();
    unawaited(_ownersStore.load());
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
        valueListenable: expansionsVisibility,
        builder: (_, visibility, __) => Observer(
          builder: (context) {
            final owner = widget.player == null
                ? _ownersStore.ofUser(widget.user!)
                : _ownersStore.ofPlayer(widget.player!);
            final games = _ownersStore.gamesOf(owner, _boardGamesStore.allBoardGames);
            final shownGames = _sorted(games.where((game) => _isShown(game, visibility)).toList());
            return CustomScrollView(
              slivers: [
                SliverToBoxAdapter(child: _filters(games, shownGames, visibility)),
                GamesSliver(
                  maxDetailLines: 2,
                  games: [for (final game in shownGames) _entry(context, game)],
                ),
              ],
            );
          },
        ),
      );

  Widget _filters(
    List<FriendGame> games,
    List<FriendGame> shownGames,
    ExpansionsVisibility visibility,
  ) {
    final text = games.isEmpty
        ? AppText.collectionEmpty
        : [
            sprintf(AppText.collectionCountFormat, [
              shownGames.length,
              shownGames.where((game) => game.isMine).length,
            ]),
            if (shownGames.isEmpty) AppText.collectionsSearchNoResults,
            AppText.collectionHint,
          ].join('\n');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (games.isNotEmpty) ...[
          SearchFilters(
            controller: _searchController,
            hintText: AppText.playerGamesSearchHint,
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
              if (games.any((game) => game.isExpansion))
                StatsFilterMenu<ExpansionsVisibility>(
                  value: visibility,
                  label: _expansionsLabel(visibility, games),
                  isActive: visibility != ExpansionsVisibility.hidden,
                  options: {
                    for (final option in ExpansionsVisibility.values)
                      option: _expansionsLabel(option, games),
                  },
                  onSelected: (option) => expansionsVisibility.value = option,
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
        Padding(
          padding: const EdgeInsets.all(Dimensions.standardSpacing),
          child: Text(text, style: AppTheme.theme.textTheme.titleMedium),
        ),
      ],
    );
  }

  bool _isShown(FriendGame game, ExpansionsVisibility visibility) =>
      switch (_filter) {
        _Filter.all => true,
        _Filter.common => game.isMine,
        _Filter.onlyTheirs => !game.isMine,
      } &&
      switch (visibility) {
        // Whoever looks for an expansion by its name has to find it
        ExpansionsVisibility.hidden =>
          !game.isExpansion || _searchController.text.trim().isNotEmpty,
        ExpansionsVisibility.shown => true,
        ExpansionsVisibility.only => game.isExpansion,
      } &&
      (_numberOfPlayers == 0 || game.isFor(_numberOfPlayers)) &&
      matchesSearchQuery(game.name, _searchController.text);

  /// They come sorted by name. Games that nobody knows enough about are the last ones.
  List<FriendGame> _sorted(List<FriendGame> games) {
    const last = 1 << 30;
    int compareBy(int Function(FriendGame game) valueOf, FriendGame game, FriendGame other) {
      final comparison = valueOf(game).compareTo(valueOf(other));
      return comparison != 0
          ? comparison
          : game.name.toLowerCase().compareTo(other.name.toLowerCase());
    }

    return switch (_sort) {
      _Sort.name => games,
      _Sort.players => games
        ..sort((game, other) => compareBy((g) => -(g.maxPlayers ?? 0), game, other)),
      _Sort.shortest => games
        ..sort((game, other) => compareBy((g) => g.minutes ?? last, game, other)),
      _Sort.longest => games
        ..sort((game, other) => compareBy((g) => -(g.minutes ?? 0), game, other)),
    };
  }

  GameEntry _entry(BuildContext context, FriendGame game) => GameEntry(
        id: game.id,
        name: game.name,
        imageUrl: game.imageUrl,
        badge: game.isMine
            ? const AppIcon(AppIcons.checked, size: _iconSize, color: AppColors.accentColor)
            : null,
        details: [
          if (game.isMine) AppText.collectionYouToo,
          [
            if (game.maxPlayers != null)
              sprintf(AppText.playStatsFilterPlayersTextFormat, [
                game.minPlayers == null || game.minPlayers == game.maxPlayers
                    ? '${game.maxPlayers}'
                    : '${game.minPlayers}-${game.maxPlayers}',
              ]),
            if ((game.minutes ?? 0) > 0) sprintf(AppText.communityMinutesFormat, [game.minutes]),
          ].join(', '),
        ].where((line) => line.isNotEmpty).join('\n'),
        onTap: _openGame(context, game),
      );

  /// Games created by hand exist only on the phone of the friend.
  VoidCallback? _openGame(BuildContext context, FriendGame game) {
    final boardGame = game.boardGame;
    if (boardGame != null && boardGame.isInAnyCollection) {
      return () => Navigator.pushNamed(
            context,
            PlaythroughsPage.pageRoute,
            arguments: PlaythroughsPageArguments(
              boardGameDetails: boardGame,
              boardGameImageHeroId: boardGame.id,
            ),
          );
    }

    return int.tryParse(game.id) == null
        ? null
        : () => Navigator.pushNamed(
              context,
              BoardGamesDetailsPage.pageRoute,
              arguments: BoardGameDetailsPageArguments(
                boardGameId: game.id,
                boardGameImageHeroId: game.id,
                navigatingFromType: CollectionsPage,
              ),
            );
  }

  String _playersLabel(int count) => count == 0
      ? AppText.communityAnyPlayers
      : sprintf(AppText.playStatsFilterPlayersTextFormat, ['$count']);

  String _expansionsLabel(ExpansionsVisibility visibility, List<FriendGame> games) =>
      switch (visibility) {
        ExpansionsVisibility.hidden => AppText.expansionsHidden,
        ExpansionsVisibility.shown => AppText.expansionsShown,
        ExpansionsVisibility.only => sprintf(
            AppText.expansionsOnlyFormat,
            [games.where((game) => game.isExpansion).length],
          ),
      };
}
