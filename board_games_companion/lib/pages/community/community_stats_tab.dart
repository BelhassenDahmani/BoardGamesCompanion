import 'dart:async';

import 'package:collection/collection.dart';
import 'package:flutter/material.dart';
import 'package:flutter_mobx/flutter_mobx.dart';
import 'package:intl/intl.dart';
import 'package:sprintf/sprintf.dart';

import '../../common/app_colors.dart';
import '../../common/app_icons.dart';
import '../../common/app_text.dart';
import '../../common/app_theme.dart';
import '../../common/dimensions.dart';
import '../../extensions/date_time_extensions.dart';
import '../../extensions/int_extensions.dart';
import '../../extensions/string_extensions.dart';
import '../../injectable.dart';
import '../../models/community/community_models.dart';
import '../../models/community/shared_play.dart';
import '../../models/hive/player.dart';
import '../../models/navigation/player_statistics_page_arguments.dart';
import '../../models/play_stats_filter.dart';
import '../../models/player_profile_statistics.dart';
import '../../stores/community_plays_store.dart';
import '../../stores/community_store.dart';
import '../../utilities/community_statistics_calculator.dart';
import '../../utilities/game_champions_calculator.dart';
import '../../utilities/player_statistics_calculator.dart';
import '../../utilities/shared_plays_converter.dart';
import '../../widgets/board_games/games_sliver.dart';
import '../../widgets/common/bgc_search_field.dart';
import '../../widgets/common/stats/vertical_statistics_item.dart';
import '../../widgets/player/player_profile_statistics_section.dart';
import '../../widgets/player_statistics/play_stats_filter_bar.dart';
import '../../widgets/player_statistics/player_statistics_row.dart';
import '../../widgets/player_statistics/statistics_card.dart';
import '../high_scores/high_scores_page.dart';
import '../player_statistics/player_plays_page.dart';
import '../player_statistics/player_statistics_view_model.dart';
import '../player_statistics/players_ranking_page.dart';
import 'champion_widgets.dart';
import 'community_widgets.dart';
import 'game_comparison_page.dart';

enum _ScoresSort {
  name,
  player,
  plays;

  String get label => switch (this) {
        _ScoresSort.name => AppText.playerGamesSortByName,
        _ScoresSort.player => AppText.communityStatsSortPlayer,
        _ScoresSort.plays => AppText.playerGamesSortByPlays,
      };
}

/// Statistics of all the plays that the members share with a community.
class CommunityStatsTab extends StatefulWidget {
  const CommunityStatsTab({
    required this.store,
    required this.playsStore,
    required this.communityId,
    required this.isBusy,
    required this.onRefresh,
    this.setup,
    super.key,
  });

  final CommunityStore store;
  final CommunityPlaysStore playsStore;
  final String communityId;
  final bool isBusy;
  final Future<void> Function() onRefresh;

  /// Shown first, for plays that are missing.
  final Widget? setup;

  @override
  State<CommunityStatsTab> createState() => _CommunityStatsTabState();
}

class _CommunityStatsTabState extends State<CommunityStatsTab> {
  static const int _fewGames = 6;
  static const int _fewScores = 5;
  static const double _iconSize = 28;
  static const double _rankWidth = 24;
  static const double _avatarSize = 40;
  static DateFormat get _dayFormat => DateFormat('d MMM y');
  static DateFormat get _weekdayFormat => DateFormat('EEEE');

  PlayStatsFilter _filter = const PlayStatsFilter();
  RankingMetric _metric = RankingMetric.wins;
  bool _hasOpenFilters = false;
  bool _hasAllGames = false;
  bool _hasAllScores = false;
  _ScoresSort _scoresSort = _ScoresSort.name;
  final _scoresSearchController = TextEditingController();

  CommunityPlays? _calculatedPlays;
  PlayStatsFilter? _calculatedFilter;
  late PlayerStatisticsViewModel _viewModel;
  late CommunityStatistics _statistics;

  @override
  void initState() {
    super.initState();
    unawaited(widget.playsStore.refreshIfOld(widget.communityId));
  }

  @override
  void dispose() {
    _scoresSearchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Observer(
        builder: (context) {
          final plays = widget.playsStore.of(widget.communityId);
          return CommunityScrollView(
            isBusy: widget.isBusy,
            onRefresh: widget.onRefresh,
            children: [
              if (widget.setup != null) widget.setup!,
              if (plays != null)
                if (plays.plays.isEmpty)
                  _text(AppText.communityStatsNone)
                else
                  ..._cards(context, plays),
            ],
          );
        },
      );

  List<Widget> _cards(BuildContext context, CommunityPlays plays) {
    _calculate(plays);
    return [
      _filters(),
      if (_viewModel.playedGames.isNotEmpty)
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: Dimensions.standardSpacing),
          child: HighScoresRow(
            store: widget.store,
            playsStore: widget.playsStore,
            phoneViewModel: () => getIt<PlayerStatisticsViewModel>(),
            communityId: widget.communityId,
          ),
        ),
      if (!plays.isShared) _text(AppText.communityStatsNotShared),
      if (_statistics.plays.isEmpty)
        _text(AppText.playStatsNoResults)
      else ...[
        _overview(),
        _ranking(context),
        _mostPlayed(context),
        if (_statistics.mostPlayedDuel != null) _rivalries(context),
        _activity(),
        _records(),
      ],
    ];
  }

  /// There may be thousands of plays, so this is only done when something has changed.
  void _calculate(CommunityPlays plays) {
    final isSamePlays = identical(plays, _calculatedPlays);
    if (!isSamePlays) {
      _viewModel = PlayerStatisticsViewModel.shared(ConvertedSharedPlays(plays.plays));
    }
    if (!isSamePlays || !identical(_filter, _calculatedFilter)) {
      _statistics = CommunityStatistics(_viewModel, _filter, DateTime.now());
    }
    _calculatedPlays = plays;
    _calculatedFilter = _filter;
  }

  Widget _text(String text) => Padding(
        padding: const EdgeInsets.all(Dimensions.standardSpacing),
        child: Text(text, style: AppTheme.theme.textTheme.titleMedium),
      );

  Widget _filters() {
    final numberOfFilters = [
      _filter.boardGameId != null,
      _filter.period != PlayStatsPeriod.allTime,
      _filter.playType != PlayType.all,
      _filter.numberOfPlayers != null,
    ].where((isActive) => isActive).length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(
            Dimensions.doubleStandardSpacing,
            Dimensions.standardSpacing,
            Dimensions.standardSpacing,
            0,
          ),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  PlayStatsFilterBar.describePeriod(_filter),
                  style: AppTheme.titleTextStyle,
                ),
              ),
              FiltersButton(
                numberOfFilters: numberOfFilters,
                isOpen: _hasOpenFilters,
                onTap: () => setState(() => _hasOpenFilters = !_hasOpenFilters),
              ),
            ],
          ),
        ),
        if (_hasOpenFilters)
          PlayStatsFilterBar(
            filter: _filter,
            playedGames: _viewModel.playedGames,
            firstYear: _viewModel.firstYear,
            onChanged: (filter) => _changeFilter(filter),
          ),
      ],
    );
  }

  void _changeFilter(PlayStatsFilter filter) => setState(() {
        _filter = filter;
        if (!_isAvailable(_metric)) {
          _metric = RankingMetric.wins;
        }
      });

  bool _isAvailable(RankingMetric metric) =>
      _filter.boardGameId == null ? isMetricForAllGames(metric) : isMetricForOneGame(metric);

  Widget _overview() => StatisticsCard(
        title: AppText.playerStatsOverallSectionTitle,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceAround,
            spacing: Dimensions.doubleStandardSpacing,
            runSpacing: Dimensions.doubleStandardSpacing,
            children: [
              VerticalStatisticsItem.withIcon(
                icon: AppIcons.play,
                iconColor: AppColors.playedGamesStatColor,
                iconSize: _iconSize,
                text: '${_statistics.plays.length}',
                subtitle: AppText.playerStatsTotalPlays,
              ),
              VerticalStatisticsItem.withIcon(
                icon: AppIcons.differentGames,
                iconColor: AppColors.averagePlayerCountStatColor,
                iconSize: _iconSize,
                text: '${_statistics.games.length}',
                subtitle: AppText.playerStatsDifferentGames,
              ),
              VerticalStatisticsItem.withIcon(
                icon: AppIcons.players,
                iconColor: AppColors.accentColor,
                iconSize: _iconSize,
                text: '${_statistics.statisticsByPlayer.length}',
                subtitle: AppText.communityStatsPlayers,
              ),
              VerticalStatisticsItem.withIcon(
                icon: AppIcons.duration,
                iconColor: AppColors.totalPlaytimeStatColor,
                iconSize: _iconSize,
                text: _statistics.playtime.inSeconds.toPlaytimeDuration(showSeconds: false),
                subtitle: AppText.playerStatsTotalPlaytime,
              ),
              VerticalStatisticsItem.withSmallIcon(
                icon: AppIcons.calendar,
                iconColor: AppColors.averagePlaytimeStatColor,
                iconSize: _iconSize,
                text: _statistics.plays.last.startDate.toDaysAgo(),
                subtitle: AppText.playerStatsLastPlayed,
              ),
            ],
          ),
        ],
      );

  Widget _ranking(BuildContext context) {
    final rankings = rankPlayers(
      statisticsByPlayer: _statistics.statisticsByPlayer,
      metric: _metric,
      minimumPlays: minimumChampionPlays,
    );
    return StatisticsCard(
      title: AppText.communityStatsRanking,
      count: rankings.length,
      children: [
        Align(
          alignment: Alignment.centerLeft,
          child: StatsFilterMenu<RankingMetric>(
            value: _metric,
            label: rankingMetricLabel(_metric),
            icon: AppIcons.sort,
            options: {
              for (final metric in RankingMetric.values)
                if (_isAvailable(metric)) metric: rankingMetricLabel(metric),
            },
            onSelected: (metric) => setState(() => _metric = metric),
          ),
        ),
        for (final ranking in rankings)
          PlayerStatisticsRow(
            leading: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                SizedBox(
                  width: _rankWidth,
                  child: Text('${ranking.rank}', style: AppTheme.theme.textTheme.displaySmall),
                ),
                _avatar(ranking.player),
              ],
            ),
            title: _userOf(ranking.player).name,
            subtitle: [
              formatPlays(ranking.statistics.totalPlays),
              if (ranking.statistics.competitiveRecord.hasPlays)
                formatWinRate(ranking.statistics.competitiveRecord),
            ].join(', '),
            value: formatRanking(_metric, ranking),
            onTap: () => _showPlays(context, ranking.player),
          ),
      ],
    );
  }

  Widget _mostPlayed(BuildContext context) => StatisticsCard(
        title: AppText.communityStatsMostPlayed,
        count: _statistics.games.length,
        children: [
          GamesBox(
            games: [
              for (final game in _hasAllGames
                  ? _statistics.games
                  : _statistics.games.take(_fewGames))
                _game(context, game),
            ],
          ),
          if (_statistics.games.length > _fewGames)
            _showAll(
              hasAll: _hasAllGames,
              onChanged: (hasAll) => setState(() => _hasAllGames = hasAll),
            ),
        ],
      );

  GameEntry _game(BuildContext context, PlayedGame game) {
    final name = game.boardGame.name;
    final champion = widget.playsStore.championOf(widget.communityId, name)?.user;
    return GameEntry(
      id: game.boardGame.id,
      name: name,
      imageUrl: widget.playsStore.photoOf(
        name,
        gameId: game.boardGame.id,
        playPhoto: game.boardGame.thumbnailUrl,
      ),
      value: formatPlays(game.plays),
      badge: champion == null
          ? null
          : CrownedAvatar(user: widget.store.user(champion.id) ?? champion),
      hasBadgeBox: false,
      onTap: () => openGameComparison(
        context,
        store: widget.store,
        playsStore: widget.playsStore,
        communityId: widget.communityId,
        gameName: name,
      ),
    );
  }

  Widget _showAll({required bool hasAll, required ValueChanged<bool> onChanged}) => Center(
        child: CommunityTextButton(
          title: hasAll ? AppText.communityStatsShowLess : AppText.communityStatsShowAll,
          onPressed: () => onChanged(!hasAll),
        ),
      );

  Widget _rivalries(BuildContext context) => StatisticsCard(
        title: AppText.communityStatsRivalries,
        children: [
          _duel(context, AppText.communityStatsMostPlayedDuel, _statistics.mostPlayedDuel!),
          if (_statistics.closestDuel != null)
            _duel(context, AppText.communityStatsClosestDuel, _statistics.closestDuel!),
        ],
      );

  Widget _duel(BuildContext context, String title, Duel duel) => PlayerStatisticsRow(
        leading: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            _avatar(duel.player, hasCrown: false),
            Transform.translate(
              offset: const Offset(-_avatarSize / 4, 0),
              child: _avatar(duel.record.opponent, hasCrown: false),
            ),
          ],
        ),
        title: sprintf(
          AppText.communityStatsDuelFormat,
          [_userOf(duel.player).name, _userOf(duel.record.opponent).name],
        ),
        subtitle: '$title\n${formatPlays(duel.record.sharedPlays)}',
        value: duel.record.competitivePlays == 0
            ? ''
            : '${duel.record.wins} - ${duel.record.losses}',
        onTap: () => _showPlays(context, duel.player, opponent: duel.record.opponent),
      );

  Widget _activity() {
    final mostActive = maxBy(
      _statistics.statisticsByPlayer.entries,
      (entry) => entry.value.totalPlays,
    )!;
    final busiestDay = _statistics.busiestDay!;
    return StatisticsCard(
      title: AppText.communityStatsActivity,
      children: [
        PlaysPerMonth(
          playsPerMonth: _statistics.playsPerMonth,
          onTap: (month) => _changeFilter(_filter.withYear(month.year, month.month)),
        ),
        PlayerStatisticsRow(
          leading: _avatar(mostActive.key, hasCrown: false),
          title: _userOf(mostActive.key).name,
          subtitle: AppText.communityStatsMostActive,
          value: formatPlays(mostActive.value.totalPlays),
        ),
        PlayerStatisticsRow(
          title: AppText.communityStatsFavouriteDay,
          // The first of January 2024 was a Monday
          value: _weekdayFormat.format(DateTime(2024, 1, _statistics.favouriteWeekday!)),
        ),
        PlayerStatisticsRow(
          title: AppText.communityStatsBusiestDay,
          subtitle: _dayFormat.format(busiestDay.day),
          value: formatPlays(busiestDay.plays),
          hasSeparator: false,
        ),
      ],
    );
  }

  Widget _records() {
    final streak = _statistics.longestStreak;
    final longestPlay = _statistics.longestPlay;
    final allScores = _statistics.bestScores;
    final scores = _foundScores();
    final isSearching = _scoresSearchController.text.trim().isNotEmpty;
    return StatisticsCard(
      title: AppText.communityStatsRecords,
      children: [
        if (streak != null)
          PlayerStatisticsRow(
            leading: _avatar(streak.player, hasCrown: false),
            title: _userOf(streak.player).name,
            subtitle: AppText.communityStatsStreak,
            value: streak.wins == 1
                ? '1'
                : sprintf(AppText.communityStatsStreakFormat, [streak.wins]),
          ),
        if (longestPlay != null)
          PlayerStatisticsRow(
            title: _viewModel.boardGame(longestPlay.boardGameId)?.name ?? '',
            subtitle:
                '${AppText.communityStatsLongest}, ${_dayFormat.format(longestPlay.startDate)}',
            value: CommunityStatistics.durationOf(longestPlay)
                .inSeconds
                .toPlaytimeDuration(showSeconds: false),
          ),
        if (allScores.isNotEmpty) ...[
          const SizedBox(height: Dimensions.standardSpacing),
          StatisticsTitle(title: AppText.communityStatsBestScores, count: scores.length),
          if (allScores.length > _fewScores) ...[
            BgcSearchField(
              controller: _scoresSearchController,
              hintText: AppText.communityStatsSearchScores,
              onChanged: (_) => setState(() {}),
            ),
            Align(
              alignment: Alignment.centerLeft,
              child: StatsFilterMenu<_ScoresSort>(
                value: _scoresSort,
                label: _scoresSort.label,
                icon: AppIcons.sort,
                options: {for (final sort in _ScoresSort.values) sort: sort.label},
                onSelected: (sort) => setState(() => _scoresSort = sort),
              ),
            ),
            if (scores.isEmpty) _text(AppText.playStatsNoResults),
          ],
          for (final best in _hasAllScores || isSearching ? scores : scores.take(_fewScores))
            PlayerStatisticsRow(
              leading: _avatar(best.player, hasCrown: false),
              title: best.boardGame.name,
              subtitle: _userOf(best.player).name,
              value: best.score,
            ),
          if (scores.length > _fewScores && !isSearching)
            _showAll(
              hasAll: _hasAllScores,
              onChanged: (hasAll) => setState(() => _hasAllScores = hasAll),
            ),
        ],
      ],
    );
  }

  List<BestScore> _foundScores() {
    String gameOf(BestScore best) => normalizeName(best.boardGame.name);
    String playerOf(BestScore best) => normalizeName(_userOf(best.player).name);
    return _statistics.bestScores
        .where((best) => matchesSearchQuery(
              '${best.boardGame.name} ${_userOf(best.player).name}',
              _scoresSearchController.text,
            ))
        .sorted((best, other) {
      final comparison = switch (_scoresSort) {
        _ScoresSort.name => 0,
        _ScoresSort.player => playerOf(best).compareTo(playerOf(other)),
        _ScoresSort.plays => other.plays.compareTo(best.plays),
      };
      return comparison != 0 ? comparison : gameOf(best).compareTo(gameOf(other));
    });
  }

  /// Whoever is the one to beat at any game wears the crown.
  Widget _avatar(Player player, {bool hasCrown = true}) {
    final user = _userOf(player);
    return hasCrown && widget.playsStore.crownsOf(widget.communityId, player.id).isNotEmpty
        ? CrownedAvatar(user: user, size: _avatarSize)
        : CommunityUserAvatar(user: user);
  }

  /// With the photo, which the plays don't have.
  CommunityUser _userOf(Player player) =>
      widget.store.user(player.id) ?? CommunityUser(id: player.id, username: player.name ?? '');

  Future<void> _showPlays(BuildContext context, Player player, {Player? opponent}) =>
      Navigator.pushNamed(
        context,
        PlayerPlaysPage.pageRoute,
        arguments: PlayerPlaysPageArguments(
          player: player,
          opponent: opponent,
          filter: _filter,
          isElsewhere: true,
          source: _viewModel,
        ),
      );
}
