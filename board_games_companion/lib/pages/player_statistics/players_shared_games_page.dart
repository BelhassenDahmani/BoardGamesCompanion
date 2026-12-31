import 'package:flutter/material.dart';
import 'package:flutter_mobx/flutter_mobx.dart';
import 'package:intl/intl.dart';
import 'package:sprintf/sprintf.dart';

import '../../common/app_icons.dart';
import '../../common/app_text.dart';
import '../../common/dimensions.dart';
import '../../extensions/string_extensions.dart';
import '../../models/hive/player.dart';
import '../../models/navigation/player_statistics_page_arguments.dart';
import '../../models/play_stats_filter.dart';
import '../../widgets/board_games/games_sliver.dart';
import '../../widgets/common/bgc_search_field.dart';
import '../../widgets/common/page_container.dart';
import '../../widgets/player/player_title.dart';
import '../../widgets/player_statistics/play_stats_filter_bar.dart';
import '../../widgets/player_statistics/player_statistics_row.dart';
import 'player_plays_page.dart';
import 'player_statistics_view_model.dart';

enum _SharedGamesSort { plays, playerWins, opponentWins, lastPlayed, name }

/// Lists the games that two players have played together, or the ones they haven't.
class PlayersSharedGamesPage extends StatefulWidget {
  const PlayersSharedGamesPage({
    required this.viewModel,
    required this.player,
    required this.opponent,
    this.isTogether = true,
    this.initialFilter = const PlayStatsFilter(),
    super.key,
  });

  static const String pageRoute = '/playersSharedGames';

  final PlayerStatisticsViewModel viewModel;
  final Player player;
  final Player opponent;
  final bool isTogether;
  final PlayStatsFilter initialFilter;

  @override
  State<PlayersSharedGamesPage> createState() => _PlayersSharedGamesPageState();
}

class _PlayersSharedGamesPageState extends State<PlayersSharedGamesPage> {
  static DateFormat get _dateFormat => DateFormat('d MMM y');

  final _searchController = TextEditingController();
  late PlayStatsFilter _filter = widget.initialFilter;
  late bool _isTogether = widget.isTogether;
  _SharedGamesSort _sort = _SharedGamesSort.plays;

  String get _playerName => widget.player.name ?? '';
  String get _opponentName => widget.opponent.name ?? '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          title: PlayerTitle.of(
            [widget.player, widget.opponent],
            title: sprintf(AppText.sharedGamesPageTitleFormat, [_playerName, _opponentName]),
          ),
        ),
        body: SafeArea(
          child: PageContainer(
            child: Observer(
              builder: (context) {
                final games = widget.viewModel
                    .sharedGames(widget.player, widget.opponent, _filter)
                    .where((game) =>
                        matchesSearchQuery(game.boardGame.name, _searchController.text))
                    .toList();
                _sortGames(games);
                final together = games.where((game) => game.playsTogether > 0).toList();
                final apart = games.where((game) => game.playsTogether == 0).toList();

                return CustomScrollView(
                  slivers: [
                    SliverToBoxAdapter(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          BgcSearchField(
                            controller: _searchController,
                            hintText: AppText.playerGamesSearchHint,
                            onChanged: (_) => setState(() {}),
                          ),
                          Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: Dimensions.standardSpacing,
                            ),
                            child: Wrap(
                              spacing: Dimensions.standardSpacing,
                              runSpacing: Dimensions.standardSpacing,
                              children: [
                                _tab(
                                  AppText.sharedGamesTogether,
                                  together.length,
                                  isTogether: true,
                                ),
                                _tab(AppText.sharedGamesApart, apart.length, isTogether: false),
                                StatsFilterMenu<_SharedGamesSort>(
                                  value: _sort,
                                  label: _sortLabel(_sort),
                                  options: {
                                    for (final sort in _SharedGamesSort.values)
                                      // Nobody wins against the other without playing together
                                      if (_isTogether || !_isByWins(sort)) sort: _sortLabel(sort),
                                  },
                                  onSelected: (sort) => setState(() => _sort = sort),
                                ),
                                const GamesLayoutMenu(),
                              ],
                            ),
                          ),
                          PlayStatsFilterBar(
                            filter: _filter,
                            playedGames: widget.viewModel.playedGames,
                            firstYear: widget.viewModel.firstYear,
                            onChanged: (filter) => setState(() => _filter = filter),
                          ),
                        ],
                      ),
                    ),
                    if (_isTogether)
                      ..._section(context, AppText.sharedGamesTogether, together)
                    else ...[
                      ..._section(
                        context,
                        AppText.sharedGamesBothApart,
                        apart.where((g) => g.playerPlays > 0 && g.opponentPlays > 0).toList(),
                      ),
                      ..._section(
                        context,
                        sprintf(AppText.sharedGamesOnlyFormat, [_playerName]),
                        apart.where((g) => g.playerPlays > 0 && g.opponentPlays == 0).toList(),
                      ),
                      ..._section(
                        context,
                        sprintf(AppText.sharedGamesOnlyFormat, [_opponentName]),
                        apart.where((g) => g.playerPlays == 0 && g.opponentPlays > 0).toList(),
                      ),
                      ..._section(
                        context,
                        AppText.sharedGamesNeither,
                        apart.where((g) => g.playerPlays == 0 && g.opponentPlays == 0).toList(),
                      ),
                    ],
                    if ((_isTogether ? together : apart).isEmpty)
                      SliverPadding(
                        padding: EdgeInsets.all(Dimensions.standardSpacing),
                        sliver: SliverToBoxAdapter(child: Text(AppText.sharedGamesEmpty)),
                      ),
                  ],
                );
              },
            ),
          ),
        ),
      );

  bool _isByWins(_SharedGamesSort sort) =>
      sort == _SharedGamesSort.playerWins || sort == _SharedGamesSort.opponentWins;

  void _sortGames(List<SharedGame> games) {
    int compareWins(int wins, int otherWins, SharedGame game, SharedGame otherGame) => wins !=
            otherWins
        ? otherWins.compareTo(wins)
        : otherGame.playsTogether.compareTo(game.playsTogether);

    switch (_sort) {
      case _SharedGamesSort.plays:
        // Already sorted by the number of plays
        break;
      case _SharedGamesSort.playerWins:
        games.sort((game, otherGame) => compareWins(
            game.record?.wins ?? 0, otherGame.record?.wins ?? 0, game, otherGame));
      case _SharedGamesSort.opponentWins:
        games.sort((game, otherGame) => compareWins(
            game.record?.losses ?? 0, otherGame.record?.losses ?? 0, game, otherGame));
      case _SharedGamesSort.lastPlayed:
        final never = DateTime.utc(0);
        games.sort((game, otherGame) =>
            (otherGame.lastTimePlayed ?? never).compareTo(game.lastTimePlayed ?? never));
      case _SharedGamesSort.name:
        games.sort((game, otherGame) => game.boardGame.name
            .toLowerCase()
            .compareTo(otherGame.boardGame.name.toLowerCase()));
    }
  }

  String _sortLabel(_SharedGamesSort sort) => switch (sort) {
        _SharedGamesSort.plays => AppText.playerGamesSortByPlays,
        _SharedGamesSort.playerWins =>
          sprintf(AppText.sharedGamesSortByWinsFormat, [_playerName]),
        _SharedGamesSort.opponentWins =>
          sprintf(AppText.sharedGamesSortByWinsFormat, [_opponentName]),
        _SharedGamesSort.lastPlayed => AppText.playersComparisonLastPlayed,
        _SharedGamesSort.name => AppText.playerGamesSortByName,
      };

  Widget _tab(String label, int count, {required bool isTogether}) => InkWell(
        onTap: () => setState(() {
          _isTogether = isTogether;
          if (!isTogether && _isByWins(_sort)) {
            _sort = _SharedGamesSort.plays;
          }
        }),
        child: StatsFilterChip(
          label: '$label ($count)',
          isActive: _isTogether == isTogether,
          icon: _isTogether == isTogether
              ? AppIcons.picked
              : AppIcons.notPicked,
        ),
      );

  List<Widget> _section(BuildContext context, String title, List<SharedGame> games) =>
      gamesSection(title, [
        for (final game in games)
          GameEntry(
            id: game.boardGame.id,
            name: game.boardGame.name,
            imageUrl: game.boardGame.thumbnailUrl,
            details: _describe(game),
            value: game.record == null ? '' : formatHeadToHead(game.record!),
            onTap: game.playerPlays + game.opponentPlays == 0
                ? null
                : () => _showPlays(context, game),
          ),
      ]);

  String? _describe(SharedGame game) {
    if (game.playsTogether > 0) {
      return [
        formatPlays(game.playsTogether),
        if (game.lastTimePlayed != null)
          sprintf(
            AppText.sharedGamesLastPlayedFormat,
            [_dateFormat.format(game.lastTimePlayed!.toLocal())],
          ),
      ].join(', ');
    }

    final details = [
      if (game.playerPlays > 0) '$_playerName: ${formatPlays(game.playerPlays)}',
      if (game.opponentPlays > 0) '$_opponentName: ${formatPlays(game.opponentPlays)}',
    ];
    return details.isEmpty ? null : details.join(', ');
  }

  void _showPlays(BuildContext context, SharedGame game) => Navigator.pushNamed(
        context,
        PlayerPlaysPage.pageRoute,
        arguments: PlayerPlaysPageArguments(
          player: game.playerPlays > 0 ? widget.player : widget.opponent,
          opponent: game.playsTogether > 0 ? widget.opponent : null,
          filter: _filter.withBoardGameId(game.boardGame.id),
        ),
      );
}
