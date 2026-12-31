import 'package:flutter/material.dart';
import 'package:flutter_mobx/flutter_mobx.dart';
import 'package:sprintf/sprintf.dart';

import '../../common/app_text.dart';
import '../../common/dimensions.dart';
import '../../extensions/int_extensions.dart';
import '../../extensions/string_extensions.dart';
import '../../models/hive/player.dart';
import '../../models/navigation/player_statistics_page_arguments.dart';
import '../../models/play_stats_filter.dart';
import '../../models/player_profile_statistics.dart';
import '../../widgets/board_games/games_sliver.dart';
import '../../widgets/common/bgc_search_field.dart';
import '../../widgets/common/coop_icon.dart';
import '../../widgets/common/page_container.dart';
import '../../widgets/player/player_title.dart';
import '../../widgets/player_statistics/play_stats_filter_bar.dart';
import '../../widgets/player_statistics/player_statistics_row.dart';
import 'player_plays_page.dart';
import 'player_statistics_view_model.dart';

enum _GamesSort { plays, wins, winRate, lastPlayed, name }

/// Lists every game a player has played. Tapping on one shows the plays of that game.
class PlayerGamesPage extends StatefulWidget {
  const PlayerGamesPage({
    required this.viewModel,
    required this.player,
    this.opponent,
    this.initialFilter = const PlayStatsFilter(),
    super.key,
  });

  static const String pageRoute = '/playerGames';

  final PlayerStatisticsViewModel viewModel;
  final Player player;

  /// When set, only the games that both players played together are listed.
  final Player? opponent;
  final PlayStatsFilter initialFilter;

  @override
  State<PlayerGamesPage> createState() => _PlayerGamesPageState();
}

class _PlayerGamesPageState extends State<PlayerGamesPage> {
  final _searchController = TextEditingController();
  _GamesSort _sort = _GamesSort.plays;
  late PlayStatsFilter _filter = widget.initialFilter;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          title: PlayerTitle.of(
            [widget.player],
            title: sprintf(AppText.playerGamesPageTitleFormat, [widget.player.name ?? '']),
          ),
        ),
        body: SafeArea(
          child: PageContainer(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                BgcSearchField(
                  controller: _searchController,
                  hintText: AppText.playerGamesSearchHint,
                  onChanged: (_) => setState(() {}),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: Dimensions.standardSpacing),
                  child: Wrap(
                    spacing: Dimensions.standardSpacing,
                    runSpacing: Dimensions.standardSpacing,
                    children: [
                      StatsFilterMenu<_GamesSort>(
                        value: _sort,
                        label: _sortLabel(_sort),
                        options: {for (final sort in _GamesSort.values) sort: _sortLabel(sort)},
                        onSelected: (sort) => setState(() => _sort = sort),
                      ),
                      const GamesLayoutMenu(),
                    ],
                  ),
                ),
                Observer(
                  builder: (_) => PlayStatsFilterBar(
                    filter: _filter,
                    playedGames: const [],
                    firstYear: widget.viewModel.firstYear,
                    hasGameFilter: false,
                    onChanged: (filter) => setState(() => _filter = filter),
                  ),
                ),
                Expanded(
                  child: Observer(
                    builder: (context) => CustomScrollView(
                      slivers: [
                        GamesSliver(games: [for (final game in _games()) _game(context, game)]),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );

  List<PlayerGameStatistics> _games() {
    final games = (widget.viewModel
                .statistics(widget.player, _filter, opponent: widget.opponent)
                ?.games ??
            <PlayerGameStatistics>[])
        .where((game) => matchesSearchQuery(game.boardGame.name, _searchController.text))
        .toList();
    int byPlays(PlayerGameStatistics game, PlayerGameStatistics otherGame) =>
        otherGame.totalPlays.compareTo(game.totalPlays);
    switch (_sort) {
      case _GamesSort.plays:
        // Already sorted by the number of plays
        break;
      case _GamesSort.wins:
        games.sort((game, otherGame) {
          final comparison = otherGame.record.wins.compareTo(game.record.wins);
          return comparison != 0 ? comparison : byPlays(game, otherGame);
        });
      case _GamesSort.winRate:
        games.sort((game, otherGame) {
          final comparison = _winRateOf(otherGame).compareTo(_winRateOf(game));
          return comparison != 0 ? comparison : byPlays(game, otherGame);
        });
      case _GamesSort.lastPlayed:
        games.sort((game, otherGame) => otherGame.lastTimePlayed!.compareTo(game.lastTimePlayed!));
      case _GamesSort.name:
        games.sort((game, otherGame) => game.boardGame.name
            .toLowerCase()
            .compareTo(otherGame.boardGame.name.toLowerCase()));
    }

    return games;
  }

  /// Games without any recorded result go to the bottom of the list.
  double _winRateOf(PlayerGameStatistics game) => game.record.hasPlays ? game.record.winRate : -1;

  GameEntry _game(BuildContext context, PlayerGameStatistics game) => GameEntry(
        id: game.boardGame.id,
        name: game.boardGame.name,
        imageUrl: game.boardGame.thumbnailUrl,
        badge: isCoopGame(game.boardGame) ? const CoopIcon() : null,
        details: [
          formatPlays(game.totalPlays),
          if (game.totalPlaytimeInSeconds > 0)
            game.totalPlaytimeInSeconds.toPlaytimeDuration(showSeconds: false),
          if (game.bestScore != null)
            sprintf(AppText.playerGamesBestScoreFormat, [game.bestScoreFormatted]),
        ].join(', '),
        value: !game.record.hasPlays
            ? ''
            : _sort == _GamesSort.wins
                ? formatWinsOutOf(game.record)
                : formatWinRate(game.record),
        onTap: () => Navigator.pushNamed(
          context,
          PlayerPlaysPage.pageRoute,
          arguments: PlayerPlaysPageArguments(
            player: widget.player,
            opponent: widget.opponent,
            isElsewhere: widget.viewModel.isElsewhere,
            source: widget.viewModel.isElsewhere ? widget.viewModel : null,
            filter: _filter.withBoardGameId(game.boardGame.id),
          ),
        ),
      );

  String _sortLabel(_GamesSort sort) => switch (sort) {
        _GamesSort.plays => AppText.playerGamesSortByPlays,
        _GamesSort.wins => AppText.playerGamesSortByWins,
        _GamesSort.winRate => AppText.playerGamesSortByWinRate,
        _GamesSort.lastPlayed => AppText.playersComparisonLastPlayed,
        _GamesSort.name => AppText.playerGamesSortByName,
      };
}
