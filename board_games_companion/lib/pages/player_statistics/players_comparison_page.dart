import 'package:flutter/material.dart';
import 'package:flutter_mobx/flutter_mobx.dart';
import 'package:sprintf/sprintf.dart';

import '../../common/app_colors.dart';
import '../../common/app_icons.dart';
import '../../common/app_text.dart';
import '../../common/app_theme.dart';
import '../../common/dimensions.dart';
import '../../common/enums/game_family.dart';
import '../../extensions/date_time_extensions.dart';
import '../../extensions/int_extensions.dart';
import '../../models/hive/player.dart';
import '../../models/navigation/player_statistics_page_arguments.dart';
import '../../models/play_stats_filter.dart';
import '../../models/player_profile_statistics.dart';
import '../../widgets/common/app_icon.dart';
import '../../widgets/common/page_container.dart';
import '../../widgets/player_statistics/play_stats_filter_bar.dart';
import '../../widgets/player_statistics/player_statistics_row.dart';
import '../../widgets/player_statistics/search_selection_page.dart';
import '../../widgets/player_statistics/statistics_card.dart';
import 'player_plays_page.dart';
import 'player_statistics_view_model.dart';
import 'players_shared_games_page.dart';

/// Compares two players side by side.
class PlayersComparisonPage extends StatefulWidget {
  const PlayersComparisonPage({
    required this.viewModel,
    this.initialPlayer,
    this.initialOpponent,
    super.key,
  });

  static const String pageRoute = '/playersComparison';

  final PlayerStatisticsViewModel viewModel;
  final Player? initialPlayer;
  final Player? initialOpponent;

  @override
  State<PlayersComparisonPage> createState() => _PlayersComparisonPageState();
}

class _PlayersComparisonPageState extends State<PlayersComparisonPage> {
  late Player? _player = widget.initialPlayer;
  late Player? _opponent = widget.initialOpponent;
  PlayStatsFilter _filter = const PlayStatsFilter();
  bool _isOnlyTogether = false;

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          title: const Text(AppText.playersComparisonPageTitle, style: AppTheme.titleTextStyle),
        ),
        body: SafeArea(
          child: PageContainer(
            child: Observer(
              builder: (context) => ListView(
                children: [
                  Padding(
                    padding: const EdgeInsets.all(Dimensions.standardSpacing),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: _PlayerPicker(
                            player: _player,
                            onTap: () async => _pickPlayer(
                              excluding: _opponent,
                              onPicked: (player) => _player = player,
                            ),
                          ),
                        ),
                        Expanded(
                          child: _PlayerPicker(
                            player: _opponent,
                            onTap: () async => _pickPlayer(
                              excluding: _player,
                              onPicked: (player) => _opponent = player,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  PlayStatsFilterBar(
                    filter: _filter,
                    playedGames: widget.viewModel.playedGames,
                    firstYear: widget.viewModel.firstYear,
                    onChanged: (filter) => setState(() => _filter = filter),
                    additionalFilters: [
                      InkWell(
                        onTap: () => setState(() => _isOnlyTogether = !_isOnlyTogether),
                        child: StatsFilterChip(
                          label: AppText.playersComparisonOnlyTogether,
                          isActive: _isOnlyTogether,
                          icon: _isOnlyTogether ? AppIcons.checked : AppIcons.unchecked,
                        ),
                      ),
                    ],
                  ),
                  if (_player == null || _opponent == null)
                    const Padding(
                      padding: EdgeInsets.all(Dimensions.standardSpacing),
                      child: Text(AppText.playersComparisonInstructions),
                    )
                  else
                    ..._comparison(context, _player!, _opponent!),
                ],
              ),
            ),
          ),
        ),
      );

  List<Widget> _comparison(BuildContext context, Player player, Player opponent) {
    final viewModel = widget.viewModel;
    final headToHeadByGame = viewModel.headToHeadByGame(player, opponent, _filter);
    final sharedGames = viewModel.sharedGames(player, opponent, _filter);
    final gamesTogether = sharedGames.where((game) => game.playsTogether > 0).length;
    var headToHead = HeadToHeadRecord(opponent: opponent);
    for (final entry in headToHeadByGame) {
      headToHead = HeadToHeadRecord(
        opponent: opponent,
        wins: headToHead.wins + entry.record.wins,
        losses: headToHead.losses + entry.record.losses,
        ties: headToHead.ties + entry.record.ties,
        sharedPlays: headToHead.sharedPlays + entry.record.sharedPlays,
      );
    }

    return [
      StatisticsCard(
        title: AppText.playerStatsHeadToHeadSectionTitle,
        children: [
          if (headToHeadByGame.isEmpty)
            const Text(AppText.playersComparisonNoPlaysTogether)
          else ...[
            _HeadToHeadScore(record: headToHead),
            PlayerStatisticsRow(
              title: sprintf(
                AppText.playerStatsPlaysTogetherFormat,
                [formatPlays(headToHead.sharedPlays)],
              ),
              onTap: () => _showPlaysTogether(context, player, opponent, _filter),
            ),
          ],
          PlayerStatisticsRow(
            title: AppText.sharedGamesTogetherRow,
            value: '$gamesTogether',
            onTap: () => _showSharedGames(context, player, opponent, isTogether: true),
          ),
          PlayerStatisticsRow(
            title: AppText.sharedGamesApartRow,
            value: '${sharedGames.length - gamesTogether}',
            hasSeparator: false,
            onTap: () => _showSharedGames(context, player, opponent, isTogether: false),
          ),
        ],
      ),
      StatisticsCard(
        title: AppText.playersComparisonPageTitle,
        children: [
          _StatisticsTable(
            isOneGame: _filter.boardGameId != null,
            statistics: viewModel.statistics(
              player,
              _filter,
              opponent: _isOnlyTogether ? opponent : null,
            ),
            opponentStatistics: viewModel.statistics(
              opponent,
              _filter,
              opponent: _isOnlyTogether ? player : null,
            ),
          ),
        ],
      ),
      if (headToHeadByGame.isNotEmpty)
        StatisticsCard(
          title: AppText.playersComparisonByGame,
          count: headToHeadByGame.length,
          children: [
            for (final entry in headToHeadByGame)
              PlayerStatisticsRow(
                title: entry.boardGame.name,
                subtitle: formatPlays(entry.record.sharedPlays),
                value: formatHeadToHead(entry.record),
                onTap: () => _showPlaysTogether(
                  context,
                  player,
                  opponent,
                  _filter.withBoardGameId(entry.boardGame.id),
                ),
              ),
          ],
        ),
    ];
  }

  void _showSharedGames(
    BuildContext context,
    Player player,
    Player opponent, {
    required bool isTogether,
  }) =>
      Navigator.pushNamed(
        context,
        PlayersSharedGamesPage.pageRoute,
        arguments: PlayersSharedGamesPageArguments(
          player: player,
          opponent: opponent,
          isTogether: isTogether,
          filter: _filter,
        ),
      );

  void _showPlaysTogether(
    BuildContext context,
    Player player,
    Player opponent,
    PlayStatsFilter filter,
  ) =>
      Navigator.pushNamed(
        context,
        PlayerPlaysPage.pageRoute,
        arguments: PlayerPlaysPageArguments(player: player, opponent: opponent, filter: filter),
      );

  Future<void> _pickPlayer({
    required Player? excluding,
    required void Function(Player player) onPicked,
  }) async {
    final player = await Navigator.push<Player>(
      context,
      MaterialPageRoute<Player>(
        settings: const RouteSettings(name: SearchSelectionPage.playersPageRoute),
        builder: (_) => SearchSelectionPage<Player>(
          title: AppText.playersComparisonPickPlayer,
          searchHint: AppText.playerPageSearchHintText,
          items: widget.viewModel.playersWithPlays
              .where((player) => player.id != excluding?.id)
              .toList(),
          nameOf: (player) => player.name ?? '',
          leadingOf: (player) => PlayerStatisticsAvatar(player: player),
        ),
      ),
    );
    if (player != null && mounted) {
      setState(() => onPicked(player));
    }
  }
}

class _PlayerPicker extends StatelessWidget {
  const _PlayerPicker({
    required this.player,
    required this.onTap,
  });

  static const double _avatarSize = 90;

  final Player? player;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => InkWell(
        onTap: onTap,
        child: Column(
          children: [
            if (player == null)
              const AppIcon(AppIcons.invite, size: _avatarSize)
            else
              PlayerStatisticsAvatar(player: player!, size: _avatarSize),
            const SizedBox(height: Dimensions.standardSpacing),
            Text(
              player?.name ?? AppText.playersComparisonPickPlayer,
              textAlign: TextAlign.center,
              style: AppTheme.theme.textTheme.displaySmall,
            ),
          ],
        ),
      );
}

class _HeadToHeadScore extends StatelessWidget {
  const _HeadToHeadScore({required this.record});

  final HeadToHeadRecord record;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.all(Dimensions.standardSpacing),
        child: Text(
          '${record.wins} - ${record.losses}${record.ties > 0 ? ' (${record.ties} T)' : ''}',
          textAlign: TextAlign.center,
          style: AppTheme.theme.textTheme.displayLarge
              ?.copyWith(fontSize: Dimensions.doubleExtraLargeFontSize),
        ),
      );
}

class _StatisticsTable extends StatelessWidget {
  const _StatisticsTable({
    required this.isOneGame,
    required this.statistics,
    required this.opponentStatistics,
  });

  final bool isOneGame;
  final PlayerProfileStatistics? statistics;
  final PlayerProfileStatistics? opponentStatistics;

  @override
  Widget build(BuildContext context) {
    if (statistics == null && opponentStatistics == null) {
      return const Text(AppText.playStatsNoResults);
    }

    return Column(
      children: [
        _row(AppText.playersRankingPlays, (s) => s.totalPlays, (s) => '${s.totalPlays}'),
        _row(AppText.playersRankingWins, (s) => s.totalWins, (s) => '${s.totalWins}'),
        _winRate(AppText.playersComparisonCompetitiveWinRate, (s) => s.competitiveRecord),
        _winRate(AppText.playersComparisonCoopWinRate, (s) => s.coopRecord),
        if (isOneGame) ...[
          _row(
            AppText.playersRankingBestScore,
            (s) => _comparableScore(s, (game) => game.bestScore),
            (s) => s.games.firstOrNull?.bestScoreFormatted ?? '-',
          ),
          _row(
            AppText.playersRankingAverageScore,
            (s) => _comparableScore(s, (game) => game.averageScore),
            (s) => s.games.firstOrNull?.averageScoreFormatted ?? '-',
          ),
        ] else ...[
          _row(
            AppText.playersRankingDifferentGames,
            (s) => s.differentGamesPlayed,
            (s) => '${s.differentGamesPlayed}',
          ),
          _row(
            AppText.playersComparisonMostPlayedGame,
            (_) => null,
            (s) => s.games.firstOrNull?.boardGame.name ?? '-',
          ),
        ],
        _row(
          AppText.playersRankingPlaytime,
          (s) => s.totalPlaytimeInSeconds,
          (s) => s.totalPlaytimeInSeconds.toPlaytimeDuration(showSeconds: false),
        ),
        _row(
          AppText.playersComparisonLastPlayed,
          (_) => null,
          (s) => s.lastTimePlayed.toDaysAgo(),
        ),
      ],
    );
  }

  /// Negated for the games where the lowest score wins, so that higher is always better.
  double? _comparableScore(
    PlayerProfileStatistics statistics,
    double? Function(PlayerGameStatistics game) scoreOf,
  ) {
    final game = statistics.games.firstOrNull;
    final score = game == null ? null : scoreOf(game);
    return game?.boardGame.settings?.gameFamily == GameFamily.LowestScore && score != null
        ? -score
        : score;
  }

  Widget _winRate(String title, WinRecord Function(PlayerProfileStatistics) recordOf) => _row(
        title,
        (s) => recordOf(s).hasPlays ? recordOf(s).winRate : null,
        (s) => recordOf(s).hasPlays
            ? '${(recordOf(s).winRate * 100).round()}%\n(${formatWinsOutOf(recordOf(s))})'
            : '-',
      );

  Widget _row(
    String title,
    num? Function(PlayerProfileStatistics statistics) valueOf,
    String Function(PlayerProfileStatistics statistics) format,
  ) {
    final value = statistics == null ? null : valueOf(statistics!);
    final opponentValue = opponentStatistics == null ? null : valueOf(opponentStatistics!);
    final comparison =
        value == null || opponentValue == null ? 0 : value.compareTo(opponentValue);

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: Dimensions.standardSpacing),
      child: Row(
        children: [
          Expanded(
            child: _Value(
              text: statistics == null ? '-' : format(statistics!),
              isBetter: comparison > 0,
            ),
          ),
          Expanded(
            child: Text(
              title,
              textAlign: TextAlign.center,
              style: AppTheme.theme.textTheme.titleMedium,
            ),
          ),
          Expanded(
            child: _Value(
              text: opponentStatistics == null ? '-' : format(opponentStatistics!),
              isBetter: comparison < 0,
            ),
          ),
        ],
      ),
    );
  }
}

class _Value extends StatelessWidget {
  const _Value({
    required this.text,
    required this.isBetter,
  });

  final String text;
  final bool isBetter;

  @override
  Widget build(BuildContext context) => Text(
        text,
        textAlign: TextAlign.center,
        style: AppTheme.theme.textTheme.displaySmall?.copyWith(
          color: isBetter ? AppColors.accentColor : AppColors.defaultTextColor,
        ),
      );
}
