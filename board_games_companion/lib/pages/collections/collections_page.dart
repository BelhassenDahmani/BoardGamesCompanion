import 'dart:async';
import 'dart:io';

import 'package:basics/basics.dart';
import 'package:board_games_companion/extensions/build_context_extensions.dart';
import 'package:fimber/fimber.dart';
import 'package:flutter/material.dart';
import 'package:flutter_mobx/flutter_mobx.dart';
import 'package:mobx/mobx.dart';
import 'package:share_plus/share_plus.dart';
import 'package:sprintf/sprintf.dart';
import 'package:tuple/tuple.dart';

import '../../common/analytics.dart';
import '../../common/app_colors.dart';
import '../../common/app_icons.dart';
import '../../common/app_styles.dart';
import '../../common/app_text.dart';
import '../../common/app_theme.dart';
import '../../common/dimensions.dart';
import '../../common/enums/games_tab.dart';
import '../../extensions/string_extensions.dart';
import '../../injectable.dart';
import '../../models/expansions_visibility.dart';
import '../../models/games_layout.dart';
import '../../models/hive/board_game_details.dart';
import '../../models/navigation/playthroughs_page_arguments.dart';
import '../../services/analytics_service.dart';
import '../../services/bgg_token_service.dart';
import '../../services/rate_and_review_service.dart';
import '../../stores/board_games_filters_store.dart';
import '../../stores/board_games_store.dart';
import '../../stores/community_store.dart';
import '../../stores/game_owners_store.dart';
import '../../utilities/screenshot_generator.dart';
import '../../utilities/start_guide.dart';
import '../../widgets/board_games/games_sliver.dart';
import '../../widgets/common/app_bar/app_bar_bottom_tab.dart';
import '../../widgets/common/app_icon.dart';
import '../../widgets/common/bgc_search_field.dart';
import '../../widgets/common/bgg_community_member_text_widget.dart';
import '../../widgets/common/bgg_community_member_user_name_text_field_widget.dart';
import '../../widgets/common/empty_page_information_panel.dart';
import '../../widgets/common/generic_error_message_widget.dart';
import '../../widgets/common/import_collections_button.dart';
import '../../widgets/common/loading_indicator_widget.dart';
import '../../widgets/common/slivers/bgc_sliver_title_header_delegate.dart';
import '../../widgets/player/owner_widgets.dart';
import '../../widgets/player_statistics/play_stats_filter_bar.dart';
import '../../widgets/player_statistics/player_statistics_row.dart';
import '../../widgets/start_guide/start_here.dart';
import '../community/community_suggestion.dart';
import '../playthroughs/playthroughs_page.dart';
import '../statistics/statistics_page.dart';
import 'collections_filter_panel.dart';
import 'collections_view_model.dart';
import 'game_owners_row.dart';
import 'owner_proposals_page.dart';
import 'package:collection/collection.dart';

enum BoardGameResultActionType {
  details,
  playthroughs,
}

class CollectionsPage extends StatefulWidget {
  const CollectionsPage(
    this.viewModel,
    this.boardGamesFiltersStore,
    this.analyticsService,
    this.rateAndReviewService, {
    required this.ownersStore,
    required this.crowns,
    super.key,
  });

  final CollectionsViewModel viewModel;
  final BoardGamesFiltersStore boardGamesFiltersStore;
  final AnalyticsService analyticsService;
  final RateAndReviewService rateAndReviewService;
  final GameOwnersStore ownersStore;

  /// The tab with the best player of each game.
  final Widget crowns;

  @override
  CollectionsPageState createState() => CollectionsPageState();
}

/// Stands for games that nobody is known to own.
const String _nobodyId = '';

class CollectionsPageState extends State<CollectionsPage>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  final _searchController = TextEditingController();
  bool _isOnlyNeverPlayed = false;

  /// Null for everybody.
  String? _ownerId;
  bool _isGroupedByOwner = false;
  late TabController _topTabController;
  late final ScreenshotGenerator _screenshotGenerator;
  late final ReactionDisposer _screenshotGeneratorReacitonDisposer;

  @override
  void initState() {
    super.initState();

    _screenshotGenerator = getIt<ScreenshotGenerator>();
    _screenshotGeneratorReacitonDisposer =
        reaction((_) => _screenshotGenerator.visualState, (generatorState) {
      generatorState.maybeWhen(
        generated: (screenshotFile) async => _shareScreenshot(context, screenshotFile),
        orElse: () {},
      );
    });

    _topTabController = TabController(
      length: GamesTab.values.length,
      vsync: this,
      initialIndex: widget.viewModel.selectedTab.index,
    );
    widget.viewModel.loadBoardGames();
    unawaited(widget.ownersStore.load());
  }

  @override
  Widget build(BuildContext context) {
    return Observer(
      builder: (_) {
        switch (widget.viewModel.futureLoadBoardGames?.status ?? FutureStatus.pending) {
          case FutureStatus.pending:
            return const LoadingIndicator();
          case FutureStatus.rejected:
            return const Center(child: GenericErrorMessage());
          case FutureStatus.fulfilled:
            // TODO Use visual states instead
            if (!widget.viewModel.anyBoardGamesInCollections &&
                (widget.viewModel.isUserNameEmpty)) {
              return const _Empty();
            }

            return Observer(
              builder: (_) {
                if (widget.viewModel.selectedTab == GamesTab.crowns) {
                  return NestedScrollView(
                    headerSliverBuilder: (_, __) => [
                      _AppBar(
                        viewModel: widget.viewModel,
                        topTabController: _topTabController,
                        analyticsService: widget.analyticsService,
                        rateAndReviewService: widget.rateAndReviewService,
                      ),
                    ],
                    body: widget.crowns,
                  );
                }

                final owners = _owners();
                if (_ownerId != _nobodyId && !owners.containsKey(_ownerId)) {
                  _ownerId = null;
                }
                final numberOfProposals = widget.viewModel.selectedTab == GamesTab.friends
                    ? widget.viewModel.boardGamesInCollection
                        .expand((boardGame) => widget.ownersStore.proposedOwnersOf(boardGame))
                        .length
                    : 0;
                final playedIds = widget.viewModel.playedBoardGameIds;
                final neverPlayedTotal = widget.viewModel.baseGamesInCollection
                    .where((boardGame) => !playedIds.contains(boardGame.id))
                    .length;
                final visibility = expansionsVisibility.value;
                final isSearching = _searchController.text.trim().isNotEmpty;
                final baseGames = _search(widget.viewModel.baseGamesInCollection)
                    .where((boardGame) =>
                        visibility != ExpansionsVisibility.only &&
                        (!_isOnlyNeverPlayed || !playedIds.contains(boardGame.id)))
                    .toList();
                // Whoever looks for an expansion by its name has to find it
                final areExpansionsListed = switch (visibility) {
                  ExpansionsVisibility.hidden => isSearching && !_isOnlyNeverPlayed,
                  ExpansionsVisibility.shown => !_isOnlyNeverPlayed,
                  ExpansionsVisibility.only => true,
                };
                final expansionsMap = {
                  for (final entry in widget.viewModel.expansionsInCollectionMap.entries)
                    if (areExpansionsListed && _search(entry.value).isNotEmpty)
                      entry.key: _search(entry.value),
                };
                return _Collection(
                  viewModel: widget.viewModel,
                  ownersStore: widget.ownersStore,
                  owners: owners,
                  numberOfProposals: numberOfProposals,
                  ownerId: _ownerId,
                  onOwnerChanged: (id) => setState(() => _ownerId = id),
                  isGroupedByOwner: _isGroupedByOwner,
                  onGroupedByOwnerChanged: (isGrouped) =>
                      setState(() => _isGroupedByOwner = isGrouped),
                  searchController: _searchController,
                  onSearchChanged: () => setState(() {}),
                  onExpansionsVisibilityChanged: (visibility) =>
                      setState(() => expansionsVisibility.value = visibility),
                  neverPlayedTotal: neverPlayedTotal,
                  isOnlyNeverPlayed: _isOnlyNeverPlayed,
                  onToggleNeverPlayed: () =>
                      setState(() => _isOnlyNeverPlayed = !_isOnlyNeverPlayed),
                  isCollectionEmpty: widget.viewModel.isCollectionEmpty,
                  hasBaseGames: baseGames.isNotEmpty,
                  baseGames: baseGames,
                  baseGamesTotal: baseGames.length,
                  hasExpansions: expansionsMap.isNotEmpty,
                  expansionsMap: expansionsMap,
                  selectedTab: widget.viewModel.selectedTab,
                  topTabController: _topTabController,
                  analyticsService: widget.analyticsService,
                  rateAndReviewService: widget.rateAndReviewService,
                  screenshotGenerator: _screenshotGenerator,
                );
              },
            );
        }
      },
    );
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    super.didChangeAppLifecycleState(state);
    widget.viewModel.loadBoardGames();
  }

  @override
  void dispose() {
    _searchController.dispose();
    _topTabController.dispose();
    _screenshotGeneratorReacitonDisposer();
    super.dispose();
  }

  List<BoardGameDetails> _search(List<BoardGameDetails> boardGames) {
    final query = _searchController.text;
    if (widget.viewModel.selectedTab != GamesTab.friends) {
      return boardGames
          .where((boardGame) => matchesSearchQuery(boardGame.name, query))
          .toList();
    }

    return boardGames.where((boardGame) {
      final owners = widget.ownersStore.ownersOf(boardGame);
      return switch (_ownerId) {
            null => true,
            _nobodyId => owners.isEmpty,
            final id => owners.any((owner) => owner.id == id),
          } &&
          matchesSearchQuery(
            [boardGame.name, ...owners.map((owner) => owner.name)].join(' '),
            query,
          );
    }).toList();
  }

  /// The owners of the games of friends, by their id.
  Map<String, String> _owners() {
    if (widget.viewModel.selectedTab != GamesTab.friends) {
      return const {};
    }

    final owners = {
      for (final boardGame in widget.viewModel.boardGamesInCollection)
        ...widget.ownersStore.ownersOf(boardGame),
    }.sortedBy((owner) => owner.name.toLowerCase());
    return {for (final owner in owners) owner.id: owner.name};
  }

  Future<void> _shareScreenshot(BuildContext context, File screenshotFile) async {
    final messenger = ScaffoldMessenger.of(context);
    final shareResult = await SharePlus.instance.share(
      ShareParams(
        files: [
          XFile(screenshotFile.path, mimeType: 'image/png'),
        ],
        sharePositionOrigin: context.iPadsShareRectangle,
      ),
    );

    Fimber.i('Screenshot sharing finished with status ${shareResult.status}');

    switch (shareResult.status) {
      case ShareResultStatus.success:
      case ShareResultStatus.unavailable:
        if (!mounted) {
          break;
        }

        messenger.showSnackBar(
          const SnackBar(
            margin: Dimensions.snackbarMargin,
            behavior: SnackBarBehavior.floating,
            content: Text(AppText.collectionsPageShareCollectionSuccessMessage),
            backgroundColor: AppColors.greenColor,
          ),
        );

        break;
      case ShareResultStatus.dismissed:
        // MK Don't do anything, user cancelled/dismissed
        break;
    }
  }
}

class _Collection extends StatelessWidget {
  const _Collection({
    required this.viewModel,
    required this.ownersStore,
    required this.owners,
    required this.numberOfProposals,
    required this.ownerId,
    required this.onOwnerChanged,
    required this.isGroupedByOwner,
    required this.onGroupedByOwnerChanged,
    required this.searchController,
    required this.onSearchChanged,
    required this.onExpansionsVisibilityChanged,
    required this.neverPlayedTotal,
    required this.isOnlyNeverPlayed,
    required this.onToggleNeverPlayed,
    required this.isCollectionEmpty,
    required this.hasBaseGames,
    required this.baseGames,
    required this.baseGamesTotal,
    required this.hasExpansions,
    required this.expansionsMap,
    required this.selectedTab,
    required this.topTabController,
    required this.analyticsService,
    required this.rateAndReviewService,
    required this.screenshotGenerator,
  });

  static const String _everybody = '*';

  final CollectionsViewModel viewModel;
  final GameOwnersStore ownersStore;

  /// Names by id, empty unless the games of friends are shown.
  final Map<String, String> owners;

  /// Owners that the user can confirm.
  final int numberOfProposals;
  final String? ownerId;
  final ValueChanged<String?> onOwnerChanged;

  /// Only for the games of friends.
  final bool isGroupedByOwner;
  final ValueChanged<bool> onGroupedByOwnerChanged;
  final TextEditingController searchController;
  final VoidCallback onSearchChanged;
  final ValueChanged<ExpansionsVisibility> onExpansionsVisibilityChanged;
  final int neverPlayedTotal;
  final bool isOnlyNeverPlayed;
  final VoidCallback onToggleNeverPlayed;
  final bool isCollectionEmpty;
  final bool hasBaseGames;
  final List<BoardGameDetails> baseGames;
  final int baseGamesTotal;
  final bool hasExpansions;
  final Map<Tuple2<String, String>, List<BoardGameDetails>> expansionsMap;
  final GamesTab selectedTab;
  final TabController topTabController;
  final AnalyticsService analyticsService;
  final RateAndReviewService rateAndReviewService;
  final ScreenshotGenerator screenshotGenerator;

  @override
  Widget build(BuildContext context) {
    return CustomScrollView(
      slivers: <Widget>[
        _AppBar(
          viewModel: viewModel,
          topTabController: topTabController,
          analyticsService: analyticsService,
          rateAndReviewService: rateAndReviewService,
        ),
        if (isCollectionEmpty)
          Observer(
            builder: (_) {
              return _EmptyCollection(
                selectedTab: selectedTab,
                userName: viewModel.userName,
              );
            },
          ),
        if (!isCollectionEmpty) ...[
          SliverToBoxAdapter(
            child: BgcSearchField(
              controller: searchController,
              hintText: AppText.collectionsSearchHintText,
              icon: AppIcons.gameShelf,
              onChanged: (_) => onSearchChanged(),
            ),
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.only(
                left: Dimensions.standardSpacing,
                bottom: Dimensions.standardSpacing,
              ),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Wrap(
                  spacing: Dimensions.standardSpacing,
                  runSpacing: Dimensions.standardSpacing,
                  children: [
                    if (viewModel.anyExpansionsInCollection)
                      StatsFilterMenu<ExpansionsVisibility>(
                        value: expansionsVisibility.value,
                        label: _expansionsLabel(expansionsVisibility.value),
                        isActive: expansionsVisibility.value != ExpansionsVisibility.hidden,
                        options: {
                          for (final visibility in ExpansionsVisibility.values)
                            visibility: _expansionsLabel(visibility),
                        },
                        onSelected: onExpansionsVisibilityChanged,
                      ),
                    InkWell(
                      onTap: onToggleNeverPlayed,
                      child: StatsFilterChip(
                        label: sprintf(AppText.collectionsNeverPlayedFormat, [neverPlayedTotal]),
                        isActive: isOnlyNeverPlayed,
                        icon: isOnlyNeverPlayed ? AppIcons.checked : AppIcons.unchecked,
                      ),
                    ),
                    if (selectedTab == GamesTab.friends)
                      StatsFilterMenu<String>(
                        value: ownerId ?? _everybody,
                        label: _ownerLabel(ownerId ?? _everybody),
                        isActive: ownerId != null,
                        options: {
                          for (final id in [_everybody, ...owners.keys, _nobodyId])
                            id: _ownerLabel(id),
                        },
                        onSelected: (id) => onOwnerChanged(id == _everybody ? null : id),
                      ),
                    if (selectedTab == GamesTab.friends)
                      StatsFilterMenu<bool>(
                        value: isGroupedByOwner,
                        label: isGroupedByOwner ? AppText.ownersByFriend : AppText.ownersByGame,
                        isActive: isGroupedByOwner,
                        icon: AppIcons.sort,
                        options: const {
                          false: AppText.ownersByGame,
                          true: AppText.ownersByFriend,
                        },
                        onSelected: onGroupedByOwnerChanged,
                      ),
                    const GamesLayoutMenu(),
                  ],
                ),
              ),
            ),
          ),
          if (selectedTab == GamesTab.friends)
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: Dimensions.standardSpacing),
                child: Text(AppText.ownersHint, style: AppTheme.theme.textTheme.titleMedium),
              ),
            ),
          if (numberOfProposals > 0)
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: Dimensions.standardSpacing),
                child: PlayerStatisticsRow(
                  leading: const AppIcon(AppIcons.friendsGames, color: AppColors.accentColor),
                  title: sprintf(AppText.ownersProposalsFormat, [numberOfProposals]),
                  subtitle: AppText.ownersProposalsHint,
                  onTap: () => Navigator.push<void>(
                    context,
                    MaterialPageRoute<void>(
                      settings: const RouteSettings(name: OwnerProposalsPage.pageRoute),
                      builder: (_) => OwnerProposalsPage(
                        ownersStore: ownersStore,
                        boardGames: viewModel.boardGamesInCollection,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          if (!hasBaseGames && !hasExpansions)
            const SliverToBoxAdapter(
              child: Padding(
                padding: EdgeInsets.all(Dimensions.standardSpacing),
                child: Text(AppText.collectionsSearchNoResults),
              ),
            ),
          if (hasBaseGames) ...[
            SliverPersistentHeader(
              delegate: BgcSliverTitleHeaderDelegate.action(
                primaryTitle: sprintf(
                  AppText.gamesPageBaseGamesSliverSectionTitleFormat,
                  [baseGamesTotal],
                ),
                action: _ShareCollectionIconButton(
                  screenshotGenerator: screenshotGenerator,
                  boardGames: [
                    ...baseGames,
                    ...expansionsMap.values.expand((expansion) => expansion)
                  ],
                ),
              ),
            ),
            if (isGroupedByOwner && selectedTab == GamesTab.friends)
              for (final (title, boardGames) in _gamesByOwner()) ...[
                SliverPersistentHeader(
                  delegate: BgcSliverTitleHeaderDelegate.title(
                    primaryTitle:
                        sprintf(AppText.ownersGroupFormat, [title, boardGames.length]),
                  ),
                ),
                _baseGames(boardGames),
              ]
            else
              _baseGames(baseGames),
          ],
          if (hasExpansions) ...[
            for (final expansionsMapEntry in expansionsMap.entries) ...[
              SliverPersistentHeader(
                delegate: BgcSliverTitleHeaderDelegate.title(
                  primaryTitle: sprintf(
                    AppText.gamesPageExpansionsSliverSectionTitleFormat,
                    [expansionsMapEntry.key.item2, expansionsMapEntry.value.length],
                  ),
                ),
              ),
              _Games(
                boardGamesDetails: expansionsMapEntry.value,
                ownersStore: ownersStore,
                hasOwners: selectedTab == GamesTab.friends,
              ),
            ]
          ]
        ],
        const SliverToBoxAdapter(
          child: SizedBox(height: Dimensions.floatingActionButtonBottomSpacing),
        ),
      ],
    );
  }

  Widget _baseGames(List<BoardGameDetails> boardGames) => _Games(
        boardGamesDetails: boardGames,
        ownersStore: ownersStore,
        hasOwners: selectedTab == GamesTab.friends,
        numberOfExpansions: {
          for (final entry in viewModel.expansionsInCollectionMap.entries)
            entry.key.item1: entry.value.length,
        },
      );

  /// A game of two friends is there twice, and what nobody owns comes last.
  List<(String, List<BoardGameDetails>)> _gamesByOwner() => [
        for (final id in [...owners.keys, _nobodyId])
          if (ownerId == null || ownerId == id)
            (
              _ownerLabel(id),
              baseGames.where((boardGame) {
                final gameOwners = ownersStore.ownersOf(boardGame);
                return id == _nobodyId
                    ? gameOwners.isEmpty
                    : gameOwners.any((owner) => owner.id == id);
              }).toList(),
            ),
      ].where((group) => group.$2.isNotEmpty).toList();

  String _ownerLabel(String id) => switch (id) {
        _everybody => AppText.ownersAnyone,
        _nobodyId => AppText.ownersUnknown,
        _ => owners[id] ?? '',
      };

  String _expansionsLabel(ExpansionsVisibility visibility) => switch (visibility) {
        ExpansionsVisibility.hidden => AppText.expansionsHidden,
        ExpansionsVisibility.shown => AppText.expansionsShown,
        ExpansionsVisibility.only =>
          sprintf(AppText.expansionsOnlyFormat, [viewModel.expansionsInCollectionTotal]),
      };
}

class _ShareCollectionIconButton extends StatelessWidget {
  const _ShareCollectionIconButton({
    required this.screenshotGenerator,
    required this.boardGames,
  });

  final ScreenshotGenerator screenshotGenerator;
  final List<BoardGameDetails> boardGames;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      icon: const AppIcon(AppIcons.share),
      onPressed: () async => screenshotGenerator.generateCollectionScreenshot(boardGames),
    );
  }
}

class _AppBar extends StatefulWidget {
  const _AppBar({
    required this.viewModel,
    required this.topTabController,
    required this.analyticsService,
    required this.rateAndReviewService,
  });

  final CollectionsViewModel viewModel;
  final TabController topTabController;
  final AnalyticsService analyticsService;
  final RateAndReviewService rateAndReviewService;

  @override
  _AppBarState createState() => _AppBarState();
}

class _AppBarState extends State<_AppBar> {
  @override
  Widget build(BuildContext context) => SliverAppBar(
        pinned: true,
        floating: true,
        forceElevated: true,
        elevation: Dimensions.defaultElevation,
        titleSpacing: Dimensions.standardSpacing,
        foregroundColor: AppColors.accentColor,
        centerTitle: false,
        title: const Text(
          AppText.collectionsPageTitle,
          style: AppTheme.titleTextStyle,
        ),
        actions: <Widget>[
          IconButton(
            tooltip: AppText.statisticsPageTitle,
            icon: const AppIcon(AppIcons.statistics, color: AppColors.accentColor),
            onPressed: () => Navigator.pushNamed(context, StatisticsPage.pageRoute),
          ),
          Observer(
            builder: (_) {
              return IconButton(
                icon: widget.viewModel.anyFiltersApplied
                    ? const AppIcon(AppIcons.filterActive, color: AppColors.accentColor)
                    : const AppIcon(AppIcons.filter, color: AppColors.accentColor),
                onPressed: widget.viewModel.anyBoardGames &&
                        widget.viewModel.selectedTab != GamesTab.crowns
                    ? () async {
                        await _openFiltersPanel(context);
                        await widget.analyticsService.logEvent(name: Analytics.filterCollection);
                        await widget.rateAndReviewService.increaseNumberOfSignificantActions();
                      }
                    : null,
              );
            },
          ),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(74),
          child: Observer(builder: (_) {
            return TabBar(
              onTap: (int index) => widget.viewModel.selectedTab = index.toCollectionsTab(),
              controller: widget.topTabController,
              tabs: <Widget>[
                AppBarBottomTab(
                  AppText.ownedCollectionToggleButtonText,
                  AppIcons.games,
                  isSelected: widget.viewModel.selectedTab == GamesTab.owned,
                ),
                AppBarBottomTab(
                  AppText.friendsCollectionToggleButtonText,
                  AppIcons.friendsGames,
                  isSelected: widget.viewModel.selectedTab == GamesTab.friends,
                ),
                AppBarBottomTab(
                  AppText.wishlistCollectionToggleButtonText,
                  AppIcons.wishlist,
                  isSelected: widget.viewModel.selectedTab == GamesTab.wishlist,
                ),
                AppBarBottomTab(
                  AppText.championCrowns,
                  AppIcons.crown,
                  isSelected: widget.viewModel.selectedTab == GamesTab.crowns,
                ),
              ],
            );
          }),
        ),
      );

  Future<void> _openFiltersPanel(BuildContext context) async {
    await showModalBottomSheet<Widget>(
      backgroundColor: AppColors.primaryColor,
      elevation: Dimensions.defaultElevation,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.only(
          topLeft: Radius.circular(AppStyles.defaultBottomSheetCornerRadius),
          topRight: Radius.circular(AppStyles.defaultBottomSheetCornerRadius),
        ),
      ),
      context: context,
      builder: (context) {
        return IntrinsicHeight(
          child: CollectionsFilterPanel(viewModel: widget.viewModel),
        );
      },
    );
  }
}

class _Games extends StatelessWidget {
  const _Games({
    required this.boardGamesDetails,
    required this.ownersStore,
    required this.hasOwners,
    this.numberOfExpansions = const {},
  });

  final List<BoardGameDetails> boardGamesDetails;
  final GameOwnersStore ownersStore;

  /// Only the games of friends say whose they are.
  final bool hasOwners;

  /// By the id of the base game.
  final Map<String, int> numberOfExpansions;

  @override
  Widget build(BuildContext context) => Observer(
        builder: (_) => GamesSliver(
          footerHeight: hasOwners ? OwnersLine.heightOf(context) : 0,
          games: [
            for (final boardGameDetails in boardGamesDetails)
              GameEntry(
                id: boardGameDetails.id,
                name: boardGameDetails.name,
                imageUrl: boardGameDetails.thumbnailUrl,
                rank: boardGameDetails.rank,
                badge: switch (numberOfExpansions[boardGameDetails.id]) {
                  null => null,
                  final number => Text(
                      sprintf(AppText.expansionsBadgeFormat, [number]),
                      style: const TextStyle(
                        color: AppColors.accentColor,
                        fontSize: Dimensions.smallFontSize,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                },
                footer: hasOwners ? _owners(boardGameDetails) : null,
                onLongPress: 
                    hasOwners ? () => pickOwners(context, ownersStore, boardGameDetails) : null,
                onTap: () => Navigator.pushNamed(
                  context,
                  PlaythroughsPage.pageRoute,
                  arguments: PlaythroughsPageArguments(
                    boardGameDetails: boardGameDetails,
                    boardGameImageHeroId: boardGameDetails.id,
                  ),
                ),
              ),
          ],
        ),
      );

  Widget _owners(BoardGameDetails boardGame) {
    final owners = ownersStore.ownersOf(boardGame);
    final proposedOwners = ownersStore.proposedOwnersOf(boardGame);
    return OwnersLine(
      owners: owners,
      label: owners.isEmpty && proposedOwners.isNotEmpty
          ? sprintf(AppText.ownersMaybeFormat, [proposedOwners.names])
          : null,
      alignment: gamesLayout.value == GamesLayout.photos
          ? MainAxisAlignment.center
          : MainAxisAlignment.start,
    );
  }
}

class _Empty extends StatelessWidget {
  const _Empty();

  @override
  Widget build(BuildContext context) {
    final communityStore = getIt<CommunityStore>();
    final guide = StartGuide(communityStore, getIt<BggTokenService>(), getIt<BoardGamesStore>());
    return CustomScrollView(
      slivers: [
        Observer(
          builder: (_) => SliverAppBar(
            pinned: true,
            floating: true,
            foregroundColor: AppColors.accentColor,
            leading: guide.isNeeded ? const StartHereMenuButton() : null,
          ),
        ),
        SliverToBoxAdapter(
          child: Observer(
            builder: (_) => Column(
              children: [
                if (guide.isNeeded) StartHere(guide: guide),
                if (guide.hasCommunity) CommunitySuggestion(store: communityStore),
              ],
            ),
          ),
        ),
        const SliverPadding(
          padding: EdgeInsets.all(Dimensions.doubleStandardSpacing),
          sliver: SliverToBoxAdapter(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Center(
                  child: Text(
                    'You have no games yet',
                    style: TextStyle(fontSize: Dimensions.extraLargeFontSize),
                  ),
                ),
                SizedBox(height: Dimensions.doubleStandardSpacing),
                AppIcon(
                  AppIcons.play,
                  size: Dimensions.emptyPageTitleIconSize,
                  color: AppColors.accentColor,
                ),
                SizedBox(height: Dimensions.doubleStandardSpacing),
                Text.rich(
                  TextSpan(
                    children: <InlineSpan>[
                      TextSpan(
                        text: 'Nothing to worry about though! ',
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
                      TextSpan(
                        text:
                            'Follow the below instructions to fill up this screen with board games.\n\n',
                      ),
                      TextSpan(text: 'Use the '),
                      TextSpan(text: 'search', style: TextStyle(fontWeight: FontWeight.bold)),
                      TextSpan(
                        text:
                            ' icon in the bottom right corner to look up any title and start adding them to your games.\n',
                      ),
                    ],
                  ),
                  textAlign: TextAlign.justify,
                  style: TextStyle(fontSize: Dimensions.mediumFontSize),
                ),
                BggCommunityMemberText(),
                _ImportDataFromBggSection(),
              ],
            ),
          ),
        ),
        const SliverToBoxAdapter(
          child: SizedBox(height: Dimensions.floatingActionButtonBottomSpacing),
        ),
      ],
    );
  }
}

class _ImportDataFromBggSection extends StatefulWidget {
  const _ImportDataFromBggSection();

  @override
  State<_ImportDataFromBggSection> createState() => _ImportDataFromBggSectionState();
}

class _ImportDataFromBggSectionState extends State<_ImportDataFromBggSection> {
  late TextEditingController bggUserNameController;

  bool? triggerImport;

  @override
  void initState() {
    super.initState();
    bggUserNameController = TextEditingController();
  }

  @override
  void dispose() {
    bggUserNameController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        BggCommunityMemberUserNameTextField(
          controller: bggUserNameController,
          onSubmit: () => setState(() {
            triggerImport = true;
          }),
        ),
        const SizedBox(height: Dimensions.standardSpacing),
        Align(
          alignment: Alignment.centerRight,
          child: ImportCollectionsButton(
            usernameCallback: () => bggUserNameController.text,
            triggerImport: triggerImport ?? false,
          ),
        ),
      ],
    );
  }
}

class _EmptyCollection extends StatelessWidget {
  const _EmptyCollection({
    required this.selectedTab,
    required this.userName,
  });

  final GamesTab selectedTab;
  final String? userName;

  @override
  Widget build(BuildContext context) {
    return SliverFillRemaining(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: Dimensions.doubleStandardSpacing),
        child: Observer(
          builder: (_) {
            return Column(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const EmptyPageInformationPanel(
                  title: AppText.collectionsPageNoGamesInCollectionTitle,
                  icon: AppIcon(
                    AppIcons.emptyChest,
                    size: Dimensions.emptyPageTitleIconSize,
                    color: AppColors.accentColor,
                  ),
                  subtitle: AppText.collectionsPageNoGamesInCollectionSubtitle,
                ),
                if (selectedTab == GamesTab.wishlist && (userName.isNotNullOrBlank)) ...[
                  const SizedBox(height: Dimensions.doubleStandardSpacing),
                  Align(
                    alignment: Alignment.centerRight,
                    child: ImportCollectionsButton(usernameCallback: () => userName!),
                  ),
                ]
              ],
            );
          },
        ),
      ),
    );
  }
}
