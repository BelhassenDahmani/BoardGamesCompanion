import 'package:flutter/material.dart';
import 'package:flutter_mobx/flutter_mobx.dart';
import 'package:intl/intl.dart';
import 'package:sprintf/sprintf.dart';

import '../../common/app_colors.dart';
import '../../common/app_icons.dart';
import '../../common/app_text.dart';
import '../../common/app_theme.dart';
import '../../common/dimensions.dart';
import '../../models/high_scores.dart';
import '../../models/hive/board_game_details.dart';
import '../../models/hive/player.dart';
import '../../models/play_stats_filter.dart';
import '../../widgets/common/page_container.dart';
import '../../widgets/player/player_title.dart';
import '../../widgets/player_statistics/play_stats_filter_bar.dart';
import '../../widgets/player_statistics/player_statistics_row.dart';
import '../community/community_widgets.dart';
import '../player_statistics/play_details_page.dart';
import '../player_statistics/player_statistics_view_model.dart';
import 'high_scores_page.dart';

/// The best scores of a game. Tapping on one opens its play.
class GameHighScoresPage extends StatefulWidget {
  const GameHighScoresPage({
    required this.viewModel,
    required this.boardGame,
    required this.nameOf,
    this.myId,
    this.initialPlayerId,
    this.initialFilter = const PlayStatsFilter(),
    super.key,
  });

  static const String pageRoute = '/gameHighScores';

  final PlayerStatisticsViewModel viewModel;
  final BoardGameDetails boardGame;
  final String Function(Player player) nameOf;
  final String? myId;
  final String? initialPlayerId;
  final PlayStatsFilter initialFilter;

  @override
  State<GameHighScoresPage> createState() => _GameHighScoresPageState();
}

class _GameHighScoresPageState extends State<GameHighScoresPage> {
  static const int _topScores = 10;
  static const double _rankWidth = 32;
  static DateFormat get _dateFormat => DateFormat('d MMM y');

  late String? _playerId = widget.initialPlayerId;
  late PlayStatsFilter _filter = widget.initialFilter.withBoardGameId(widget.boardGame.id);
  bool _isOnePerPlayer = false;
  bool _hasAll = false;

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(widget.boardGame.name, style: AppTheme.titleTextStyle)),
        body: SafeArea(
          child: PageContainer(
            child: Observer(
              builder: (context) {
                final game = widget.viewModel.highScores(_filter).firstOrNull;
                final scores = game == null ? const <HighScore>[] : _findScores(game);
                final shownScores = _hasAll ? scores : scores.take(_topScores).toList();
                return ListView(
                  padding: const EdgeInsets.all(Dimensions.standardSpacing),
                  children: [
                    _filters(),
                    if (scores.isEmpty)
                      Padding(
                        padding: const EdgeInsets.all(Dimensions.standardSpacing),
                        child: Text(
                          AppText.highScoresNone,
                          style: AppTheme.theme.textTheme.titleMedium,
                        ),
                      ),
                    for (final (index, score) in shownScores.indexed)
                      _score(context, score, index + 1),
                    if (scores.length > _topScores)
                      CommunityTextButton(
                        title: _hasAll
                            ? AppText.highScoresTop
                            : sprintf(AppText.highScoresAllFormat, [scores.length]),
                        onPressed: () => setState(() => _hasAll = !_hasAll),
                      ),
                  ],
                );
              },
            ),
          ),
        ),
      );

  List<HighScore> _findScores(GameHighScores game) => _playerId != null
      ? game.scores.where((score) => score.player.id == _playerId).toList()
      : _isOnePerPlayer
          ? game.bestPerPlayer
          : game.scores;

  Widget _filters() => PlayStatsFilterBar(
        filter: _filter,
        playedGames: const [],
        firstYear: widget.viewModel.firstYear,
        hasGameFilter: false,
        hasTypeFilter: false,
        // The game always stays
        canClear: false,
        onChanged: (filter) => setState(() => _filter = filter),
        additionalFilters: [
          HighScoresPlayerMenu(
            players: widget.viewModel.playersWithPlays,
            playerId: _playerId,
            myId: widget.myId,
            nameOf: widget.nameOf,
            onChanged: (playerId) => setState(() => _playerId = playerId),
          ),
          if (_playerId == null)
            InkWell(
              onTap: () => setState(() => _isOnePerPlayer = !_isOnePerPlayer),
              child: StatsFilterChip(
                label: AppText.highScoresOnePerPlayer,
                isActive: _isOnePerPlayer,
                icon: _isOnePerPlayer ? AppIcons.checked : AppIcons.unchecked,
              ),
            ),
        ],
      );

  Widget _score(BuildContext context, HighScore score, int rank) => PlayerStatisticsRow(
        leading: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              width: _rankWidth,
              child: Text(
                '#$rank',
                style: AppTheme.theme.textTheme.bodyLarge?.copyWith(
                  color: rank == 1 ? AppColors.accentColor : AppColors.secondaryTextColor,
                  fontWeight: rank == 1 ? FontWeight.bold : null,
                ),
              ),
            ),
            PlayerTitleAvatar(player: score.player),
          ],
        ),
        title: widget.nameOf(score.player),
        subtitle: [
          _dateFormat.format(score.time.toLocal()),
          sprintf(
            AppText.highScoresPlayersFormat,
            [score.playthrough.playerIds.length],
          ),
        ].join(', '),
        value: score.pointsFormatted,
        onTap: () => _openPlay(context, score),
      );

  Future<void> _openPlay(BuildContext context, HighScore score) async {
    final play = widget.viewModel
        .plays(score.player, _filter)
        .where((play) => play.playthrough.id == score.playthrough.id)
        .firstOrNull;
    if (play != null) {
      await openPlay(
        context,
        widget.viewModel,
        play,
        goBackPageRoute: GameHighScoresPage.pageRoute,
      );
    }
  }
}
