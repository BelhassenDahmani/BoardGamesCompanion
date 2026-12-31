import 'package:collection/collection.dart';
import 'package:flutter/material.dart';
import 'package:flutter_mobx/flutter_mobx.dart';

import '../../common/app_icons.dart';
import '../../common/app_text.dart';
import '../../common/app_theme.dart';
import '../../common/dimensions.dart';
import '../../injectable.dart';
import '../../models/play_stats_filter.dart';
import '../../stores/board_games_store.dart';
import '../../stores/community_plays_store.dart';
import '../../stores/community_store.dart';
import '../../stores/playthroughs_store.dart';
import '../../utilities/game_champions_calculator.dart';
import '../../utilities/shared_plays_converter.dart';
import '../../widgets/common/default_icon.dart';
import '../../widgets/common/elevated_icon_button.dart';
import '../../widgets/common/page_container.dart';
import '../../widgets/player/player_profile_statistics_section.dart';
import '../../widgets/player_statistics/statistics_card.dart';
import '../../widgets/playthrough/unfinished_plays_card.dart';
import '../player_statistics/player_statistics_view_model.dart';
import 'game_comparison_page.dart';

Future<void> openGameStatistics(
  BuildContext context, {
  required CommunityStore store,
  required CommunityPlaysStore playsStore,
  required String communityId,
  required String gameName,
}) =>
    Navigator.push<void>(
      context,
      MaterialPageRoute<void>(
        settings: const RouteSettings(name: GameStatisticsPage.pageRoute),
        builder: (_) => GameStatisticsPage(
          store: store,
          playsStore: playsStore,
          viewModel: getIt<PlayerStatisticsViewModel>(),
          communityId: communityId,
          gameName: gameName,
          playthroughsStore: getIt<PlaythroughsStore>(),
          boardGamesStore: getIt<BoardGamesStore>(),
        ),
      ),
    );

/// How the user does at one game: all plays on this phone, or else the shared ones.
class GameStatisticsPage extends StatelessWidget {
  const GameStatisticsPage({
    required this.store,
    required this.playsStore,
    required this.viewModel,
    required this.communityId,
    required this.gameName,
    this.playthroughsStore,
    this.boardGamesStore,
    super.key,
  });

  static const String pageRoute = '/gameStatistics';
  static const _parts = [
    PlayerStatisticsPart.overview,
    PlayerStatisticsPart.rivals,
    PlayerStatisticsPart.activity,
  ];

  final CommunityStore store;
  final CommunityPlaysStore playsStore;
  final PlayerStatisticsViewModel viewModel;
  final String communityId;
  final String gameName;

  /// Set to point out plays that aren't finished.
  final PlaythroughsStore? playthroughsStore;
  final BoardGamesStore? boardGamesStore;

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(gameName, style: AppTheme.titleTextStyle)),
        body: SafeArea(
          child: PageContainer(
            child: Observer(
              builder: (context) => ListView(
                children: [
                  Padding(
                    padding: const EdgeInsets.all(Dimensions.standardSpacing),
                    child: ElevatedIconButton(
                      title: AppText.gameCompare,
                      icon: const DefaultIcon(AppIcons.compare),
                      onPressed: () => openGameComparison(
                        context,
                        store: store,
                        playsStore: playsStore,
                        communityId: communityId,
                        gameName: gameName,
                      ),
                    ),
                  ),
                  if (playthroughsStore != null && boardGamesStore != null)
                    UnfinishedPlaysCard(
                      playthroughsStore: playthroughsStore!,
                      boardGamesStore: boardGamesStore!,
                      gameName: gameName,
                      goBackPageRoute: pageRoute,
                    ),
                  ..._statistics(viewModel, viewModel.me?.id) ??
                      _statistics(
                        PlayerStatisticsViewModel.shared(
                          ConvertedSharedPlays(playsStore.of(communityId)?.plays ?? const []),
                        ),
                        store.me?.id,
                        isShared: true,
                      ) ??
                      [
                        StatisticsCard(
                          title: AppText.gameMyStats,
                          children: [Text(AppText.gameMyStatsNone)],
                        ),
                      ],
                ],
              ),
            ),
          ),
        ),
      );

  /// Null when there isn't a single play.
  List<Widget>? _statistics(
    PlayerStatisticsViewModel viewModel,
    String? playerId, {
    bool isShared = false,
  }) {
    final player = playerId == null ? null : viewModel.player(playerId);
    final boardGame = viewModel.playedGames.firstWhereOrNull(
      (boardGame) => championKeyOf(boardGame.name) == championKeyOf(gameName),
    );
    if (player == null || boardGame == null) {
      return null;
    }

    final filter = PlayStatsFilter(boardGameId: boardGame.id);
    final statistics = viewModel.statistics(player, filter);
    return statistics == null
        ? null
        : [
            for (final part in _parts)
              PlayerProfileStatisticsSection(
                part: part,
                filter: filter,
                player: player,
                isElsewhere: isShared,
                source: isShared ? viewModel : null,
                statistics: statistics,
              ),
          ];
  }
}

/// On the page of a game, once the user is in a community.
class CompareGameRow extends StatelessWidget {
  const CompareGameRow({
    required this.store,
    required this.playsStore,
    required this.gameName,
    super.key,
  });

  final CommunityStore store;
  final CommunityPlaysStore playsStore;
  final String gameName;

  @override
  Widget build(BuildContext context) => Observer(
        builder: (context) => store.communities.isEmpty
            ? const SizedBox.shrink()
            : Center(
                child: ElevatedIconButton(
                  title: AppText.gameCompare,
                  icon: const DefaultIcon(AppIcons.compare),
                  onPressed: () => openGameComparison(
                    context,
                    store: store,
                    playsStore: playsStore,
                    gameName: gameName,
                  ),
                ),
              ),
      );
}
