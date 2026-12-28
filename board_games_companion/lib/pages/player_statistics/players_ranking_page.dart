import 'package:flutter/material.dart';
import 'package:flutter_mobx/flutter_mobx.dart';
import 'package:sprintf/sprintf.dart';

import '../../common/app_icons.dart';
import '../../common/app_text.dart';
import '../../common/app_theme.dart';
import '../../common/dimensions.dart';
import '../../extensions/int_extensions.dart';
import '../../models/navigation/player_statistics_page_arguments.dart';
import '../../models/play_stats_filter.dart';
import '../../models/player_profile_statistics.dart';
import '../../widgets/common/app_icon.dart';
import '../../widgets/common/page_container.dart';
import '../../widgets/player_statistics/play_stats_filter_bar.dart';
import '../../widgets/player_statistics/player_statistics_row.dart';
import '../../widgets/player_statistics/statistics_card.dart';
import 'player_plays_page.dart';
import 'player_statistics_view_model.dart';

/// Ranks all players by a metric picked by the user.
class PlayersRankingPage extends StatefulWidget {
  const PlayersRankingPage({
    required this.viewModel,
    this.initialFilter = const PlayStatsFilter(),
    super.key,
  });

  static const String pageRoute = '/playersRanking';

  final PlayerStatisticsViewModel viewModel;
  final PlayStatsFilter initialFilter;

  @override
  State<PlayersRankingPage> createState() => _PlayersRankingPageState();
}

class _PlayersRankingPageState extends State<PlayersRankingPage> {
  static const List<int> _minimumPlaysOptions = [1, 3, 5, 10, 20];

  late PlayStatsFilter _filter = widget.initialFilter;
  RankingMetric _metric = RankingMetric.wins;
  int _minimumPlays = 5;

  bool get _usesMinimumPlays =>
      _metric == RankingMetric.winRate || _metric == RankingMetric.averageScore;

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          title: const Text(AppText.playersRankingPageTitle, style: AppTheme.titleTextStyle),
        ),
        body: SafeArea(
          child: PageContainer(
            child: Observer(
              builder: (context) {
                final rankings = widget.viewModel.ranking(
                  _filter,
                  _metric,
                  minimumPlays: _minimumPlays,
                );
                return ListView(
                  children: [
                    _metrics(),
                    PlayStatsFilterBar(
                      filter: _filter,
                      playedGames: widget.viewModel.playedGames,
                      firstYear: widget.viewModel.firstYear,
                      onChanged: (filter) => _updateFilter(filter),
                      additionalFilters: [if (_usesMinimumPlays) _minimumPlaysMenu()],
                    ),
                    if (_filter.boardGameId == null)
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: Dimensions.standardSpacing),
                        child: Text(
                          AppText.playersRankingScoresHint,
                          style: AppTheme.theme.textTheme.titleMedium,
                        ),
                      ),
                    StatisticsCard(
                      title: _metricLabel(_metric),
                      count: rankings.length,
                      children: [
                        if (rankings.isEmpty) const Text(AppText.playStatsNoResults),
                        for (final ranking in rankings) _ranking(context, ranking),
                      ],
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      );

  Widget _metrics() => Padding(
        padding: const EdgeInsets.fromLTRB(
          Dimensions.standardSpacing,
          Dimensions.standardSpacing,
          Dimensions.standardSpacing,
          0,
        ),
        child: Row(
          children: [
            const AppIcon(AppIcons.sort),
            const SizedBox(width: Dimensions.standardSpacing),
            StatsFilterMenu<RankingMetric>(
              value: _metric,
              label: _metricLabel(_metric),
              isActive: true,
              options: {
                for (final metric in RankingMetric.values)
                  if (_filter.boardGameId != null ? _isForOneGame(metric) : _isForAllGames(metric))
                    metric: _metricLabel(metric),
              },
              onSelected: (metric) => setState(() => _metric = metric),
            ),
          ],
        ),
      );

  Widget _minimumPlaysMenu() => StatsFilterMenu<int>(
        value: _minimumPlays,
        label: _minimumPlaysLabel(_minimumPlays),
        options: {
          for (final minimumPlays in _minimumPlaysOptions)
            minimumPlays: _minimumPlaysLabel(minimumPlays),
        },
        onSelected: (minimumPlays) => setState(() => _minimumPlays = minimumPlays),
      );

  Widget _ranking(BuildContext context, PlayerRanking ranking) {
    final statistics = ranking.statistics;
    return PlayerStatisticsRow(
      leading: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            width: 32,
            child: Text('${ranking.rank}', style: AppTheme.theme.textTheme.displaySmall),
          ),
          PlayerStatisticsAvatar(player: ranking.player),
        ],
      ),
      title: ranking.player.name ?? '',
      subtitle: [
        formatPlays(statistics.totalPlays),
        if (statistics.competitiveRecord.hasPlays)
          formatWinRate(statistics.competitiveRecord)
        else if (statistics.coopRecord.hasPlays)
          formatWinRate(statistics.coopRecord),
      ].join(', '),
      value: switch (_metric) {
        RankingMetric.winRate => '${(ranking.value * 100).round()}%',
        RankingMetric.playtime => ranking.value.toInt().toPlaytimeDuration(showSeconds: false),
        RankingMetric.bestScore => statistics.games.single.bestScoreFormatted!,
        RankingMetric.averageScore => statistics.games.single.averageScoreFormatted!,
        _ => '${ranking.value}',
      },
      onTap: () => Navigator.pushNamed(
        context,
        PlayerPlaysPage.pageRoute,
        arguments: PlayerPlaysPageArguments(
          player: ranking.player,
          filter: _filter,
          isElsewhere: widget.viewModel.isElsewhere,
          source: widget.viewModel.isElsewhere ? widget.viewModel : null,
        ),
      ),
    );
  }

  void _updateFilter(PlayStatsFilter filter) => setState(() {
        _filter = filter;
        final isAvailable =
            filter.boardGameId != null ? _isForOneGame(_metric) : _isForAllGames(_metric);
        if (!isAvailable) {
          _metric = RankingMetric.wins;
        }
      });

  bool _isForOneGame(RankingMetric metric) => metric != RankingMetric.differentGames;

  bool _isForAllGames(RankingMetric metric) =>
      metric != RankingMetric.bestScore && metric != RankingMetric.averageScore;

  String _minimumPlaysLabel(int minimumPlays) => minimumPlays == 1
      ? AppText.playersRankingNoMinimumPlays
      : sprintf(AppText.playersRankingMinimumPlaysFormat, [minimumPlays]);

  String _metricLabel(RankingMetric metric) => switch (metric) {
        RankingMetric.wins => AppText.playersRankingWins,
        RankingMetric.winRate => AppText.playersRankingWinRate,
        RankingMetric.plays => AppText.playersRankingPlays,
        RankingMetric.differentGames => AppText.playersRankingDifferentGames,
        RankingMetric.playtime => AppText.playersRankingPlaytime,
        RankingMetric.bestScore => AppText.playersRankingBestScore,
        RankingMetric.averageScore => AppText.playersRankingAverageScore,
      };
}
