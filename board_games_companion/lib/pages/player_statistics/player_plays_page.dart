import 'package:collection/collection.dart';
import 'package:flutter/material.dart';
import 'package:flutter_mobx/flutter_mobx.dart';
import 'package:intl/intl.dart';
import 'package:sprintf/sprintf.dart';

import '../../common/app_colors.dart';
import '../../common/app_icons.dart';
import '../../common/app_text.dart';
import '../../common/dimensions.dart';
import '../../extensions/int_extensions.dart';
import '../../models/hive/player.dart';
import '../../models/navigation/player_statistics_page_arguments.dart';
import '../../models/play_search.dart';
import '../../models/play_stats_filter.dart';
import '../../models/player_profile_statistics.dart';
import '../../utilities/players_sorting.dart';
import '../../widgets/common/app_icon.dart';
import '../../widgets/common/page_container.dart';
import '../../widgets/player/player_title.dart';
import '../../widgets/player_statistics/play_search_bar.dart';
import '../../widgets/player_statistics/play_stats_filter_bar.dart';
import '../../widgets/player_statistics/player_statistics_row.dart';
import '../plays/board_game_playthrough.dart';
import 'play_details_page.dart';
import 'player_statistics_view_model.dart';
import 'players_ranking_page.dart';

enum _ResultFilter { all, won, lost }

/// Lists the plays of a player. Tapping on one opens its details.
class PlayerPlaysPage extends StatefulWidget {
  const PlayerPlaysPage({
    required this.viewModel,
    required this.player,
    this.opponent,
    this.initialFilter = const PlayStatsFilter(),
    super.key,
  });

  static const String pageRoute = '/playerPlays';

  final PlayerStatisticsViewModel viewModel;
  final Player player;
  final Player? opponent;
  final PlayStatsFilter initialFilter;

  @override
  State<PlayerPlaysPage> createState() => _PlayerPlaysPageState();
}

class _PlayerPlaysPageState extends State<PlayerPlaysPage> {
  static DateFormat get _dateFormat => DateFormat('d MMM y');

  late PlaySearch _search = PlaySearch(filter: widget.initialFilter);
  _ResultFilter _resultFilter = _ResultFilter.all;

  PlayStatsFilter get _filter => _search.filter;

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          title: PlayerTitle.of(
            [widget.player, if (widget.opponent != null) widget.opponent!],
            title: widget.opponent == null
                ? sprintf(AppText.playerPlaysPageTitleFormat, [widget.player.name ?? ''])
                : sprintf(
                    AppText.playerPlaysPageTogetherTitleFormat,
                    [widget.player.name ?? '', widget.opponent!.name ?? ''],
                  ),
          ),
          actions: [
            // Friends of friends aren't ranked
            if (!widget.viewModel.isElsewhere)
              IconButton(
              icon: const AppIcon(AppIcons.ranking, color: AppColors.accentColor),
              tooltip: AppText.playersRankingPageTitle,
              onPressed: () => Navigator.pushNamed(
                context,
                PlayersRankingPage.pageRoute,
                arguments: PlayersRankingPageArguments(filter: _filter),
              ),
            ),
          ],
        ),
        body: SafeArea(
          child: PageContainer(
            child: Observer(
              builder: (context) {
                final everyPlay = widget.viewModel
                    .plays(widget.player, const PlayStatsFilter(), opponent: widget.opponent);
                final plays = _findPlays();
                final statistics = widget.viewModel
                    .statistics(widget.player, _filter, opponent: widget.opponent);

                return ListView.builder(
                  itemCount: plays.length + 1,
                  itemBuilder: (context, index) => index == 0
                      ? _header(statistics, everyPlay, plays.length)
                      : Padding(
                          padding:
                              const EdgeInsets.symmetric(horizontal: Dimensions.standardSpacing),
                          child: _play(context, plays[index - 1]),
                        ),
                );
              },
            ),
          ),
        ),
      );

  List<PlayerPlay> _findPlays() {
    final playsById = {
      for (final play
          in widget.viewModel.plays(widget.player, _filter, opponent: widget.opponent))
        if (switch (_resultFilter) {
          _ResultFilter.all => true,
          _ResultFilter.won => play.result?.isWin ?? false,
          _ResultFilter.lost => !(play.result?.isWin ?? true),
        })
          play.playthrough.id: play,
    };
    final results = _search
        // The plays are already filtered
        .copyWith(filter: const PlayStatsFilter())
        .apply(
          widget.viewModel.withScores(playsById.values.toList()),
          expansionNamesOf: widget.viewModel.expansionNames,
          now: DateTime.now(),
        );
    if (_search.sort == PlaysSort.highestScore) {
      // The score of the player is the one on the list
      mergeSort(
        results,
        compare: (play, otherPlay) => _scoreIn(otherPlay).compareTo(_scoreIn(play)),
      );
    }

    return [for (final result in results) playsById[result.playthrough.id]!];
  }

  /// Plays without points go to the bottom of the list.
  double _scoreIn(BoardGamePlaythrough play) =>
      play.playthrough.playerScores
          .firstWhereOrNull((playerScore) => playerScore.score.playerId == widget.player.id)
          ?.score
          .score ??
      double.negativeInfinity;

  Widget _header(
    PlayerProfileStatistics? statistics,
    List<PlayerPlay> everyPlay,
    int numberOfPlays,
  ) {
    final playersById = {
      for (final play in everyPlay)
        for (final opponent in play.opponents) opponent.id: opponent,
    };
    return PlaySearchBar(
      search: _search,
      onChanged: (search) => setState(() => _search = search),
      onCleared: () => _resultFilter = _ResultFilter.all,
      numberOfResults: numberOfPlays,
      numberOfPlays: everyPlay.length,
      players: [
        widget.player,
        ...sortPlayers(
          playersById.values.toList(),
          PlayersSort.mostPlayed,
          everyPlay.map((play) => play.playthrough),
        ),
      ],
      playedGames: widget.viewModel.playedGames,
      firstYear: widget.viewModel.firstYear,
      // They aren't shared with the community
      hasNotesAndExpansions: !widget.viewModel.isElsewhere,
      summary: statistics == null ? null : _summary(statistics, numberOfPlays),
      numberOfMoreFilters: _resultFilter == _ResultFilter.all ? 0 : 1,
      moreFilters: [
        StatsFilterMenu<_ResultFilter>(
          value: _resultFilter,
          label: _resultLabel(_resultFilter),
          isActive: _resultFilter != _ResultFilter.all,
          options: {
            for (final result in _ResultFilter.values) result: _resultLabel(result),
          },
          onSelected: (result) => setState(() => _resultFilter = result),
        ),
      ],
    );
  }

  String _summary(PlayerProfileStatistics statistics, int numberOfPlays) {
    final game = _filter.boardGameId == null ? null : statistics.games.firstOrNull;
    return [
      formatPlays(numberOfPlays),
      // Only when they are about the same plays
      if (_resultFilter == _ResultFilter.all &&
          !_search.copyWith(filter: const PlayStatsFilter()).isActive) ...[
        if (statistics.competitiveRecord.hasPlays)
          formatWinRate(statistics.competitiveRecord)
        else if (statistics.coopRecord.hasPlays)
          formatWinRate(statistics.coopRecord),
        if (game?.bestScore != null) ...[
          '${AppText.playersRankingBestScore.toLowerCase()} ${game!.bestScoreFormatted}',
          '${AppText.playersRankingAverageScore.toLowerCase()} ${game.averageScoreFormatted}',
        ],
      ],
    ].join(', ');
  }

  Widget _play(BuildContext context, PlayerPlay play) {
    final result = play.result;
    final details = [
      _dateFormat.format(play.playthrough.startDate.toLocal()),
      if (result?.place != null)
        sprintf(AppText.playerPlaysPlaceFormat, [
          result!.place,
          result.place.toOrdinalAbbreviation(),
          result.numberOfRankedPlayers,
        ]),
      if (play.score != null) sprintf(AppText.playerPlaysPointsFormat, [play.score]),
    ].join(', ');
    final opponents = play.opponents.map((opponent) => opponent.name ?? '').join(', ');
    final expansions = widget.viewModel.expansionNames(play.playthrough.id);

    return PlayerStatisticsRow(
      title: play.boardGame?.name ?? AppText.playerPlaysRemovedGame,
      isCoop: result?.isCoop ?? isCoopGame(play.boardGame),
      subtitle: [
        if (expansions.isNotEmpty) '+ ${expansions.join(', ')}',
        details,
        if (opponents.isNotEmpty) sprintf(AppText.playerPlaysWithFormat, [opponents]),
      ].join('\n'),
      value: result == null
          ? ''
          : result.isWin
              ? AppText.playerPlaysWon
              : AppText.playerPlaysLost,
      valueColor: (result?.isWin ?? false) ? AppColors.greenColor : AppColors.redColor,
      onTap: play.boardGame == null
          ? null
          : () => openPlay(
                context,
                widget.viewModel,
                play,
                goBackPageRoute: PlayerPlaysPage.pageRoute,
              ),
    );
  }

  String _resultLabel(_ResultFilter result) => switch (result) {
        _ResultFilter.all => AppText.playerPlaysAllResults,
        _ResultFilter.won => AppText.playerPlaysWon,
        _ResultFilter.lost => AppText.playerPlaysLost,
      };
}
