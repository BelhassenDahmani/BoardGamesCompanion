import 'dart:async';

import 'package:convex_bottom_bar/convex_bottom_bar.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:flutter/material.dart';
import 'package:flutter_mobx/flutter_mobx.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../common/app_colors.dart';
import '../../common/app_icons.dart';
import '../../common/app_text.dart';
import '../../common/app_theme.dart';
import '../../common/dimensions.dart';
import '../../injectable.dart';
import '../../models/bgg/bgg_plays_import_raport.dart';
import '../../models/hive/player.dart';
import '../../models/navigation/board_game_details_page_arguments.dart';
import '../../stores/board_games_store.dart';
import '../../stores/community_plays_store.dart';
import '../../stores/community_store.dart';
import '../../stores/game_owners_store.dart';
import '../../stores/playthroughs_store.dart';
import '../../utilities/launcher_helper.dart';
import '../../widgets/bottom_tab_icon.dart';
import '../../widgets/common/app_icon.dart';
import '../../widgets/common/loading_overlay.dart';
import '../../widgets/common/page_container.dart';
import '../../widgets/playthrough/unfinished_plays_card.dart';
import '../base_page_state.dart';
import '../board_game_details/board_game_details_page.dart';
import '../collections/game_owners_row.dart';
import '../community/game_statistics_page.dart';
import 'bgg_plays_import_report_dialog.dart';
import 'playthroughs_game_settings_page.dart';
import 'playthroughs_history_page.dart';
import 'playthroughs_log_game_page.dart';
import 'playthroughs_statistics_page.dart';
import 'playthroughs_view_model.dart';

class PlaythroughsPage extends StatefulWidget {
  const PlaythroughsPage({
    required this.viewModel,
    this.initialExpansionIds = const {},
    this.initialPlayers = const [],
    this.initialTabIndex = 0,
    super.key,
  });

  static const String pageRoute = '/playthroughs';

  static const int historyTabIndex = 1;
  static const int logGameTabIndex = 2;

  final PlaythroughsViewModel viewModel;
  final Set<String> initialExpansionIds;
  final List<Player> initialPlayers;
  final int initialTabIndex;

  @override
  PlaythroughsPageState createState() => PlaythroughsPageState();
}

class PlaythroughsPageState extends BasePageState<PlaythroughsPage>
    with SingleTickerProviderStateMixin {
  late TabController tabController;
  static const int _numberOfTabs = 4;

  bool _showImportGamesLoadingIndicator = false;

  static final GlobalKey<ScaffoldMessengerState> playthroughsPageGlobalKey =
      GlobalKey<ScaffoldMessengerState>();

  @override
  void initState() {
    super.initState();

    tabController = TabController(
      initialIndex: widget.initialTabIndex,
      length: _numberOfTabs,
      vsync: this,
    );
  }

  @override
  Widget build(BuildContext context) {
    final scaffold = ScaffoldMessenger(
      key: playthroughsPageGlobalKey,
      child: Scaffold(
        resizeToAvoidBottomInset: false,
        appBar: AppBar(
          title: Text(widget.viewModel.boardGameName, style: AppTheme.titleTextStyle),
          actions: <Widget>[
            if (!widget.viewModel.isCreatedByUser)
              IconButton(
                icon: const AppIcon(AppIcons.music, color: AppColors.accentColor),
                onPressed: () async => _openGamesMusicPlaylist(context),
              ),
            Observer(
              builder: (BuildContext context) {
                if (!widget.viewModel.canImportGames) {
                  return const SizedBox.shrink();
                }

                return IconButton(
                  icon: const AppIcon(AppIcons.download, color: AppColors.accentColor),
                  onPressed: () => _importBggPlays(context),
                );
              },
            ),
            IconButton(
              icon: const AppIcon(AppIcons.info, color: AppColors.accentColor),
              onPressed: () => _navigateToBoardGameDetails(context),
            ),
          ],
        ),
        body: SafeArea(
          child: PageContainer(
            child: TabBarView(
              controller: tabController,
              children: <Widget>[
                PlaythroughStatistcsPage(
                  boardGameImageHeroId: widget.viewModel.boardGameImageHeroId,
                  header: Column(
                    children: [
                      GameOwnersRow(
                        ownersStore: getIt<GameOwnersStore>(),
                        boardGamesStore: getIt<BoardGamesStore>(),
                        boardGameId: widget.viewModel.boardGameId,
                      ),
                      CompareGameRow(
                        store: getIt<CommunityStore>(),
                        playsStore: getIt<CommunityPlaysStore>(),
                        gameName: widget.viewModel.boardGameName,
                      ),
                      UnfinishedPlaysCard(
                        playthroughsStore: getIt<PlaythroughsStore>(),
                        boardGamesStore: getIt<BoardGamesStore>(),
                        gameName: widget.viewModel.boardGameName,
                        goBackPageRoute: PlaythroughsPage.pageRoute,
                      ),
                    ],
                  ),
                ),
                const PlaythroughsHistoryPage(),
                PlaythroughsLogGamePage(
                  parentPageTabController: tabController,
                  initialExpansionIds: widget.initialExpansionIds,
                  initialPlayers: widget.initialPlayers,
                ),
                const PlaythroughsGameSettingsPage()
              ],
            ),
          ),
        ),
        bottomNavigationBar: ConvexAppBar(
          controller: tabController,
          backgroundColor: AppColors.bottomTabBackgroundColor,
          top: -Dimensions.bottomTabTopHeight,
          items: <TabItem<BottomTabIcon>>[
            TabItem<BottomTabIcon>(
              title: AppText.playthroughPageStatsBottomTabTitle,
              icon: BottomTabIcon(iconData: AppIcons.statistics),
              activeIcon: BottomTabIcon(iconData: AppIcons.statistics, isActive: true),
            ),
            TabItem<BottomTabIcon>(
              title: AppText.playthroughPageHistoryBottomTabTitle,
              icon: BottomTabIcon(iconData: AppIcons.history),
              activeIcon: BottomTabIcon(iconData: AppIcons.history, isActive: true),
            ),
            TabItem<BottomTabIcon>(
              title: AppText.playthroughPageLogGameBottomTabTitle,
              icon: BottomTabIcon(iconData: AppIcons.play),
              activeIcon: BottomTabIcon(iconData: AppIcons.play, isActive: true),
            ),
            TabItem<BottomTabIcon>(
              title: AppText.playthroughPageGameSettingsLogGameBottomTabTitle,
              icon: BottomTabIcon(iconData: AppIcons.settings),
              activeIcon:
                  BottomTabIcon(iconData: AppIcons.settings, isActive: true),
            ),
          ],
          initialActiveIndex: widget.initialTabIndex,
          activeColor: AppColors.accentColor,
          color: AppColors.inactiveBottomTabColor,
          onTap: (int tabIndex) => widget.viewModel.trackTabChange(tabIndex),
        ),
      ),
    );

    if (_showImportGamesLoadingIndicator) {
      return LoadingOverlay(title: AppText.importPlaysLoadingIndicator, child: scaffold);
    }

    return scaffold;
  }

  Future<void> _navigateToBoardGameDetails(BuildContext context) async {
    await Navigator.pushNamed(
      context,
      BoardGamesDetailsPage.pageRoute,
      arguments: BoardGameDetailsPageArguments(
        boardGameId: widget.viewModel.boardGameId,
        boardGameImageHeroId: widget.viewModel.boardGameId,
        navigatingFromType: PlaythroughsPage,
      ),
    );
  }

  Future<void> _openGamesMusicPlaylist(BuildContext context) async {
    unawaited(widget.viewModel.trackOpenGamesPlaylist());
    await LauncherHelper.launchUri(
      context,
      widget.viewModel.gamePlaylistUrl,
      launchMode: LaunchMode.externalApplication,
    );
  }

  Future<void> _importBggPlays(BuildContext context) async {
    try {
      setState(() {
        _showImportGamesLoadingIndicator = true;
      });
      await widget.viewModel.importPlays(widget.viewModel.userName!, widget.viewModel.boardGameId);
      if (!context.mounted) {
        return;
      }

      if (widget.viewModel.bggPlaysImportRaport!.playsToImportTotal > 0) {
        await _showImportPlaysReportDialog(
          context,
          widget.viewModel.userName!,
          widget.viewModel.boardGameId,
          widget.viewModel.bggPlaysImportRaport!,
        );
      } else {
        _showNoPlaysToImportDialog(context);
      }
    } catch (e, stack) {
      FirebaseCrashlytics.instance.recordError(e, stack);
    } finally {
      if (context.mounted) {
        setState(() {
          _showImportGamesLoadingIndicator = false;
        });
      }
    }
  }

  void _showNoPlaysToImportDialog(BuildContext context) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        margin: Dimensions.snackbarMargin,
        content: Text(AppText.importPlaysReportNoPlaysToImportError),
        action: SnackBarAction(
          label: AppText.ok,
          onPressed: () {
            ScaffoldMessenger.of(context).hideCurrentSnackBar(reason: SnackBarClosedReason.dismiss);
          },
        ),
      ),
    );
  }

  Future<void> _showImportPlaysReportDialog(
    BuildContext context,
    String username,
    String boardGameId,
    BggPlaysImportRaport bggPlaysImportRaport,
  ) async {
    await showGeneralDialog<void>(
      context: context,
      routeSettings: const RouteSettings(name: BggPlaysImportReportDialog.pageRoute),
      pageBuilder: (_, __, ___) {
        return BggPlaysImportReportDialog(
          username: username,
          boardGameId: boardGameId,
          report: bggPlaysImportRaport,
        );
      },
    );
  }
}
