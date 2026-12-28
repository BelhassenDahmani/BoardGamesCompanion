import 'package:flutter/material.dart';
import 'package:flutter_mobx/flutter_mobx.dart';
import 'package:intl/intl.dart';
import 'package:sprintf/sprintf.dart';

import '../../common/app_colors.dart';
import '../../common/app_icons.dart';
import '../../common/app_text.dart';
import '../../common/app_theme.dart';
import '../../common/dimensions.dart';
import '../../extensions/int_extensions.dart';
import '../../extensions/string_extensions.dart';
import '../../models/hive/player.dart';
import '../../models/navigation/edit_playthrough_page_arguments.dart';
import '../../models/navigation/player_statistics_page_arguments.dart';
import '../../models/play_stats_filter.dart';
import '../../models/player_profile_statistics.dart';
import '../../widgets/common/app_icon.dart';
import '../../widgets/common/bgc_search_field.dart';
import '../../widgets/common/page_container.dart';
import '../../widgets/player_statistics/play_stats_filter_bar.dart';
import '../../widgets/player_statistics/player_statistics_row.dart';
import '../edit_playthrough/edit_playthrough_page.dart';
import 'player_statistics_view_model.dart';
import 'players_ranking_page.dart';

enum _ResultFilter { all, won, lost }

enum _PlayerPlaysSort { newest, oldest, longest, game }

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
  static final DateFormat _dateFormat = DateFormat('d MMM y');

  late PlayStatsFilter _filter = widget.initialFilter;
  _ResultFilter _resultFilter = _ResultFilter.all;
  _PlayerPlaysSort _sort = _PlayerPlaysSort.newest;
  final _searchController = TextEditingController();

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          title: Text(
            widget.opponent == null
                ? sprintf(AppText.playerPlaysPageTitleFormat, [widget.player.name ?? ''])
                : sprintf(
                    AppText.playerPlaysPageTogetherTitleFormat,
                    [widget.player.name ?? '', widget.opponent!.name ?? ''],
                  ),
            style: AppTheme.titleTextStyle,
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
                final plays = widget.viewModel
                    .plays(widget.player, _filter, opponent: widget.opponent)
                    .where((play) => switch (_resultFilter) {
                          _ResultFilter.all => true,
                          _ResultFilter.won => play.result?.isWin ?? false,
                          _ResultFilter.lost => !(play.result?.isWin ?? true),
                        })
                    .where((play) => matchesSearchQuery(
                          [
                            play.boardGame?.name ?? '',
                            ...play.opponents.map((opponent) => opponent.name ?? ''),
                            ...widget.viewModel.expansionNames(play.playthrough.id),
                          ].join(' '),
                          _searchController.text,
                        ))
                    .toList();
                _sortPlays(plays);
                final statistics = widget.viewModel
                    .statistics(widget.player, _filter, opponent: widget.opponent);

                return ListView.builder(
                  itemCount: plays.length + 1,
                  itemBuilder: (context, index) => index == 0
                      ? _header(statistics, plays.length)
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

  Widget _header(PlayerProfileStatistics? statistics, int numberOfPlays) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          BgcSearchField(
            controller: _searchController,
            hintText: AppText.playSearchHint,
            onChanged: (_) => setState(() {}),
          ),
          PlayStatsFilterBar(
            filter: _filter,
            playedGames: widget.viewModel.playedGames,
            firstYear: widget.viewModel.firstYear,
            onChanged: (filter) => setState(() => _filter = filter),
            additionalFilters: [
              StatsFilterMenu<_PlayerPlaysSort>(
                value: _sort,
                label: _sortLabel(_sort),
                options: {for (final sort in _PlayerPlaysSort.values) sort: _sortLabel(sort)},
                onSelected: (sort) => setState(() => _sort = sort),
              ),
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
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: Dimensions.standardSpacing),
            child: Text(
              numberOfPlays == 0 || statistics == null
                  ? AppText.playStatsNoResults
                  : _summary(statistics, numberOfPlays),
              style: AppTheme.theme.textTheme.displaySmall,
            ),
          ),
          const SizedBox(height: Dimensions.standardSpacing),
        ],
      );

  String _summary(PlayerProfileStatistics statistics, int numberOfPlays) {
    final game = _filter.boardGameId == null ? null : statistics.games.firstOrNull;
    return [
      formatPlays(numberOfPlays),
      if (_resultFilter == _ResultFilter.all && _searchController.text.trim().isEmpty) ...[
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
      onTap: play.boardGame == null || widget.viewModel.isElsewhere
          ? null
          : () => Navigator.pushNamed(
                context,
                EditPlaythroughPage.pageRoute,
                arguments: EditPlaythroughPageArguments(
                  playthroughId: play.playthrough.id,
                  boardGameId: play.boardGame!.id,
                  goBackPageRoute: PlayerPlaysPage.pageRoute,
                ),
              ),
    );
  }

  /// The plays are already sorted, most recent first.
  void _sortPlays(List<PlayerPlay> plays) {
    Duration durationOf(PlayerPlay play) =>
        play.playthrough.endDate?.difference(play.playthrough.startDate) ?? Duration.zero;
    switch (_sort) {
      case _PlayerPlaysSort.newest:
        break;
      case _PlayerPlaysSort.oldest:
        plays.sort((play, otherPlay) =>
            play.playthrough.startDate.compareTo(otherPlay.playthrough.startDate));
      case _PlayerPlaysSort.longest:
        plays.sort((play, otherPlay) => durationOf(otherPlay).compareTo(durationOf(play)));
      case _PlayerPlaysSort.game:
        plays.sort((play, otherPlay) => (play.boardGame?.name ?? '')
            .toLowerCase()
            .compareTo((otherPlay.boardGame?.name ?? '').toLowerCase()));
    }
  }

  String _sortLabel(_PlayerPlaysSort sort) => switch (sort) {
        _PlayerPlaysSort.newest => AppText.playsSortNewest,
        _PlayerPlaysSort.oldest => AppText.playsSortOldest,
        _PlayerPlaysSort.longest => AppText.playsSortLongest,
        _PlayerPlaysSort.game => AppText.playsSortGame,
      };

  String _resultLabel(_ResultFilter result) => switch (result) {
        _ResultFilter.all => AppText.playerPlaysAllResults,
        _ResultFilter.won => AppText.playerPlaysWon,
        _ResultFilter.lost => AppText.playerPlaysLost,
      };
}
