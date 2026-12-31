import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_mobx/flutter_mobx.dart';
import 'package:sprintf/sprintf.dart';

import '../../common/app_colors.dart';
import '../../common/app_icons.dart';
import '../../common/app_text.dart';
import '../../common/app_theme.dart';
import '../../common/dimensions.dart';
import '../../extensions/date_time_extensions.dart';
import '../../models/bgg/ranked_game.dart';
import '../../models/hive/board_game_details.dart';
import '../../models/navigation/board_game_details_page_arguments.dart';
import '../../stores/bgg_ranking_store.dart';
import '../../stores/board_games_store.dart';
import '../../stores/playthroughs_store.dart';
import '../../widgets/common/app_icon.dart';
import '../../widgets/common/default_icon.dart';
import '../../widgets/common/elevated_icon_button.dart';
import '../../widgets/common/loading_indicator_widget.dart';
import '../../widgets/common/notification_bell.dart';
import '../../widgets/common/page_container.dart';
import '../../widgets/common/section_tab_bar.dart';
import '../board_game_details/board_game_details_page.dart';
import '../hot_board_games/hot_board_games_view_model.dart';
import 'bgg_games_list.dart';

/// What is good and what is popular on BGG.
class BggPage extends StatefulWidget {
  const BggPage({
    required this.hotViewModel,
    required this.rankingStore,
    required this.boardGamesStore,
    required this.playthroughsStore,
    super.key,
  });

  final HotBoardGamesViewModel hotViewModel;
  final BggRankingStore rankingStore;
  final BoardGamesStore boardGamesStore;
  final PlaythroughsStore playthroughsStore;

  @override
  State<BggPage> createState() => _BggPageState();
}

class _BggPageState extends State<BggPage> {
  BggRankingStore get _rankingStore => widget.rankingStore;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    await widget.hotViewModel.loadHotBoardGames();
    // Today's popular games may be tomorrow's best ones
    await _rankingStore.load(_hotIds);
  }

  Iterable<String> get _hotIds =>
      widget.hotViewModel.hotBoardGames?.map((game) => game.id) ?? const [];

  Future<void> _refreshHot() async {
    widget.hotViewModel.refresh();
    await widget.hotViewModel.loadHotBoardGames();
  }

  @override
  Widget build(BuildContext context) => DefaultTabController(
        length: 2,
        child: Scaffold(
          appBar: AppBar(
            title: const Text(AppText.bggPageTitle, style: AppTheme.titleTextStyle),
            leading: IconButton(
              icon: const AppIcon(AppIcons.menu),
              onPressed: () => Scaffold.of(context).openDrawer(),
            ),
            actions: const [NotificationBell()],
            bottom: SectionTabBar(titles: [AppText.bggRankingTab, AppText.bggHotTab]),
          ),
          body: PageContainer(
            child: TabBarView(
              children: [
                KeptTab(child: Observer(builder: (_) => _ranking())),
                KeptTab(child: Observer(builder: (_) => _hot())),
              ],
            ),
          ),
        ),
      );

  Widget _ranking() => _rankingStore.bestGames.isEmpty
      ? _NoRanking(store: _rankingStore, onRetry: () => _rankingStore.refresh(_hotIds))
      : BggGamesList(
          games: _rankingStore.bestGames.toList(),
          boardGamesStore: widget.boardGamesStore,
          playthroughsStore: widget.playthroughsStore,
          onRefresh: () => _rankingStore.refresh(_hotIds),
          onGameTap: (game) => _showGame(game),
          header: _RankingHeader(
            store: _rankingStore,
            onRefresh: () => _rankingStore.refresh(_hotIds),
          ),
        );

  Widget _hot() {
    final viewModel = widget.hotViewModel;
    final games = [
      for (final game in viewModel.hotBoardGames ?? const <BoardGameDetails>[])
        (_rankingStore.game(game.id) ??
                RankedGame(
                  id: game.id,
                  name: game.name,
                  thumbnailUrl: game.thumbnailUrl,
                  year: game.yearPublished,
                ))
            .withRank(game.rank),
    ];
    return viewModel.visualState.when(
      loading: () => const LoadingIndicator(),
      failedLoading: () => _hotError(),
      loaded: () => games.isEmpty
          ? _hotError()
          : BggGamesList(
              games: games,
              boardGamesStore: widget.boardGamesStore,
              playthroughsStore: widget.playthroughsStore,
              onRefresh: () => _refreshHot(),
              onGameTap: (game) {
                viewModel.trackViewHotBoardGame(game.toBoardGame());
                _showGame(game);
              },
              header: Text(AppText.bggHotHint),
            ),
    );
  }

  Widget _hotError() => Padding(
        padding: const EdgeInsets.all(Dimensions.doubleStandardSpacing),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(AppText.searchBoardGamesPageHotBoardGamesErrorPartOne),
            const SizedBox(height: Dimensions.standardSpacing),
            ElevatedIconButton(
              icon: const DefaultIcon(AppIcons.refresh),
              title: AppText.searchBoardGamesPageHotBoardGamesErrorRetryButtonText,
              onPressed: () => _refreshHot(),
            ),
          ],
        ),
      );

  Future<void> _showGame(RankedGame game) async {
    // The page of the game only knows the games that are on this phone
    if (!widget.boardGamesStore.allBoardGamesMap.containsKey(game.id)) {
      await widget.boardGamesStore.addOrUpdateBoardGame(game.toBoardGame());
    }
    if (!mounted) {
      return;
    }

    await Navigator.pushNamed(
      context,
      BoardGamesDetailsPage.pageRoute,
      arguments: BoardGameDetailsPageArguments(
        boardGameId: game.id,
        boardGameImageHeroId: game.id,
        navigatingFromType: BggPage,
      ),
    );
  }
}

/// Says how far the ranking is, or why there is none.
class _NoRanking extends StatelessWidget {
  const _NoRanking({required this.store, required this.onRetry});

  final BggRankingStore store;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Observer(
        builder: (_) {
          final failure = store.failure;
          final percentage = ((store.progress ?? 0) * 100).round();
          return Padding(
            padding: const EdgeInsets.all(Dimensions.doubleStandardSpacing),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: Dimensions.doubleStandardSpacing,
              children: failure == null
                  ? [
                      const LoadingIndicator(),
                      Text(
                        '${AppText.bggRankingLoading} $percentage%',
                        style: AppTheme.theme.textTheme.bodyLarge,
                        textAlign: TextAlign.center,
                      ),
                      LinearProgressIndicator(value: store.progress),
                      Text(AppText.bggRankingLoadingHint, textAlign: TextAlign.center),
                    ]
                  : [
                      Text(
                        switch (failure) {
                          RankingFailure.noAnswer => AppText.bggRankingFailed,
                          RankingFailure.incomplete => AppText.bggRankingIncomplete,
                        },
                        textAlign: TextAlign.center,
                      ),
                      Center(
                        child: ElevatedIconButton(
                          icon: const DefaultIcon(AppIcons.refresh),
                          title: AppText.searchBoardGamesPageHotBoardGamesErrorRetryButtonText,
                          onPressed: onRetry,
                        ),
                      ),
                    ],
            ),
          );
        },
      );
}

class _RankingHeader extends StatelessWidget {
  const _RankingHeader({required this.store, required this.onRefresh});

  final BggRankingStore store;
  final VoidCallback onRefresh;

  @override
  Widget build(BuildContext context) => Observer(
        builder: (_) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text([
                    AppText.bggRankingHint,
                    if (store.updatedAt != null)
                      sprintf(AppText.bggUpdatedFormat, [store.updatedAt.toDaysAgo().toLowerCase()]),
                    if (store.progress != null) AppText.bggRankingUpdating,
                  ].join('\n')),
                ),
                IconButton(
                  tooltip: AppText.bggRefresh,
                  icon: const AppIcon(AppIcons.refresh, color: AppColors.accentColor),
                  onPressed: store.progress == null ? onRefresh : null,
                ),
              ],
            ),
            if (store.progress != null) LinearProgressIndicator(value: store.progress),
            if (store.failure != null)
              Text(AppText.bggRankingNotUpdated, style: TextStyle(color: AppColors.redColor)),
          ],
        ),
      );
}
