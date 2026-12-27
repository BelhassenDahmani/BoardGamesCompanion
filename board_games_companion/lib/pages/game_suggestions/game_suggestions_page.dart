import 'package:flutter/material.dart';
import 'package:flutter_mobx/flutter_mobx.dart';
import 'package:sprintf/sprintf.dart';

import '../../common/app_colors.dart';
import '../../common/app_text.dart';
import '../../common/app_theme.dart';
import '../../common/dimensions.dart';
import '../../extensions/date_time_extensions.dart';
import '../../extensions/int_extensions.dart';
import '../../extensions/string_extensions.dart';
import '../../models/hive/player.dart';
import '../../models/navigation/play_now_arguments.dart';
import '../../models/play_stats_filter.dart';
import '../../services/expansions_service.dart';
import '../../stores/board_games_store.dart';
import '../../stores/player_extras_store.dart';
import '../../stores/players_store.dart';
import '../../stores/playthroughs_store.dart';
import '../../utilities/game_suggester.dart';
import '../../utilities/players_sorting.dart';
import '../../widgets/board_games/board_game_tile.dart';
import '../../widgets/common/bgc_search_field.dart';
import '../../widgets/common/default_icon.dart';
import '../../widgets/common/elevated_icon_button.dart';
import '../../widgets/common/page_container.dart';
import '../../widgets/player_statistics/play_stats_filter_bar.dart';
import '../../widgets/player_statistics/player_statistics_row.dart';
import '../../widgets/player_statistics/search_selection_page.dart';
import '../../widgets/player_statistics/statistics_card.dart';

/// Tells which games fit the people at the table and the time they have.
class GameSuggestionsPage extends StatefulWidget {
  const GameSuggestionsPage({
    required this.boardGamesStore,
    required this.playthroughsStore,
    required this.playersStore,
    required this.extrasStore,
    required this.expansionsService,
    super.key,
  });

  static const String pageRoute = '/gameSuggestions';

  final BoardGamesStore boardGamesStore;
  final PlaythroughsStore playthroughsStore;
  final PlayersStore playersStore;
  final PlayerExtrasStore extrasStore;
  final ExpansionsService expansionsService;

  @override
  State<GameSuggestionsPage> createState() => _GameSuggestionsPageState();
}

class _GameSuggestionsPageState extends State<GameSuggestionsPage> {
  static const int _numberOfUsualPlayers = 8;
  static const int _maxGuests = 10;
  static const List<int> _timeLimitsInMinutes = [30, 45, 60, 90, 120, 180, 240];

  final _searchController = TextEditingController();
  late SuggestionCriteria _criteria = SuggestionCriteria(
    playerIds: {
      if (widget.playersStore.playersById.containsKey(widget.extrasStore.myPlayerId))
        widget.extrasStore.myPlayerId!,
    },
  );
  SuggestionsSort _sort = SuggestionsSort.longestAgo;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          title: const Text(AppText.suggestionsPageTitle, style: AppTheme.titleTextStyle),
        ),
        body: SafeArea(
          child: PageContainer(
            child: Observer(
              builder: (context) {
                final suggestions = suggestGames(
                  boardGames: widget.boardGamesStore.allBoardGames.where((game) =>
                      game.isInAnyCollection &&
                      widget.expansionsService.baseGameOf(game.id) == null),
                  finishedPlaythroughs: widget.playthroughsStore.finishedPlaythroughs,
                  ownedExpansionsOf: (boardGameId) => widget.expansionsService
                      .expansionsOf(boardGameId)
                      .where((expansion) => expansion.isOwned ?? false)
                      .toList(),
                  criteria: _criteria,
                  sort: _sort,
                )
                    .where((suggestion) => matchesSearchQuery(
                          suggestion.boardGame.name,
                          _searchController.text,
                        ))
                    .toList();

                return CustomScrollView(
                  slivers: [
                    SliverToBoxAdapter(child: _players(context)),
                    SliverToBoxAdapter(child: _filters()),
                    SliverToBoxAdapter(
                      child: BgcSearchField(
                        controller: _searchController,
                        hintText: AppText.playerGamesSearchHint,
                        onChanged: (_) => setState(() {}),
                      ),
                    ),
                    SliverToBoxAdapter(child: _summary(context, suggestions)),
                    SliverPadding(
                      padding: const EdgeInsets.symmetric(horizontal: Dimensions.standardSpacing),
                      sliver: SliverList.builder(
                        itemCount: suggestions.length,
                        itemBuilder: (context, index) => _suggestion(context, suggestions[index]),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      );

  Widget _players(BuildContext context) {
    final players = sortPlayers(
      widget.playersStore.activePlayers,
      PlayersSort.mostPlayed,
      widget.playthroughsStore.finishedPlaythroughs,
    );
    bool isSelected(Player player) => _criteria.playerIds.contains(player.id);
    final usualPlayers = players.take(_numberOfUsualPlayers).toList();
    final listedPlayers = [
      ...usualPlayers,
      ...players.skip(_numberOfUsualPlayers).where((player) => isSelected(player)),
    ];
    final otherPlayers = players.where((player) => !listedPlayers.contains(player)).toList();

    return StatisticsCard(
      title: AppText.suggestionsWho,
      count: _criteria.numberOfPlayers,
      children: [
        Wrap(
          spacing: Dimensions.standardSpacing,
          runSpacing: Dimensions.standardSpacing,
          children: [
            for (final player in listedPlayers)
              InkWell(
                onTap: () => _togglePlayer(player),
                child: StatsFilterChip(
                  label: player.name ?? '',
                  isActive: isSelected(player),
                  icon: isSelected(player) ? Icons.check_box : Icons.check_box_outline_blank,
                ),
              ),
            if (otherPlayers.isNotEmpty)
              InkWell(
                onTap: () async => _pickOtherPlayer(context, otherPlayers),
                child: const StatsFilterChip(
                  label: AppText.expansionsOther,
                  icon: Icons.search,
                ),
              ),
            StatsFilterMenu<int>(
              value: _criteria.guests,
              label: _guestsLabel(_criteria.guests),
              isActive: _criteria.guests > 0,
              options: {
                for (var guests = 0; guests <= _maxGuests; guests++) guests: _guestsLabel(guests),
              },
              onSelected: (guests) => _update(_criteria.copyWith(guests: guests)),
            ),
          ],
        ),
      ],
    );
  }

  Widget _filters() => Padding(
        padding: const EdgeInsets.symmetric(horizontal: Dimensions.standardSpacing),
        child: Wrap(
          spacing: Dimensions.standardSpacing,
          runSpacing: Dimensions.standardSpacing,
          children: [
            StatsFilterMenu<int>(
              value: _criteria.maxMinutes ?? 0,
              label: _timeLabel(_criteria.maxMinutes ?? 0),
              isActive: _criteria.maxMinutes != null,
              options: {
                0: _timeLabel(0),
                for (final minutes in _timeLimitsInMinutes) minutes: _timeLabel(minutes),
              },
              onSelected: (minutes) => _update(
                _criteria.copyWith(maxMinutes: () => minutes == 0 ? null : minutes),
              ),
            ),
            _toggle(
              AppText.sharedGamesApart,
              isActive: _criteria.isOnlyNeverTogether,
              toggled: () => _criteria.copyWith(
                isOnlyNeverTogether: !_criteria.isOnlyNeverTogether,
              ),
            ),
            StatsFilterMenu<PlayType>(
              value: _criteria.playType,
              label: _playTypeLabel(_criteria.playType),
              isActive: _criteria.playType != PlayType.all,
              options: {for (final type in PlayType.values) type: _playTypeLabel(type)},
              onSelected: (type) => _update(_criteria.copyWith(playType: type)),
            ),
            StatsFilterMenu<GameComplexity>(
              value: _criteria.complexity,
              label: _complexityLabel(_criteria.complexity),
              isActive: _criteria.complexity != GameComplexity.any,
              options: {
                for (final complexity in GameComplexity.values)
                  complexity: _complexityLabel(complexity),
              },
              onSelected: (complexity) => _update(_criteria.copyWith(complexity: complexity)),
            ),
            _toggle(
              AppText.suggestionsOnlyOwned,
              isActive: _criteria.isOnlyOwned,
              toggled: () => _criteria.copyWith(isOnlyOwned: !_criteria.isOnlyOwned),
            ),
            StatsFilterMenu<SuggestionsSort>(
              value: _sort,
              label: _sortLabel(_sort),
              options: {for (final sort in SuggestionsSort.values) sort: _sortLabel(sort)},
              onSelected: (sort) => setState(() => _sort = sort),
            ),
          ],
        ),
      );

  Widget _summary(BuildContext context, List<GameSuggestion> suggestions) => Padding(
        padding: const EdgeInsets.all(Dimensions.standardSpacing),
        child: suggestions.isEmpty
            ? const Text(AppText.suggestionsNone)
            : Row(
                children: [
                  Expanded(
                    child: Text(
                      sprintf(AppText.suggestionsCountFormat, [suggestions.length]),
                      style: AppTheme.theme.textTheme.displaySmall,
                    ),
                  ),
                  ElevatedIconButton(
                    title: AppText.suggestionsPickOne,
                    icon: const DefaultIcon(Icons.casino),
                    onPressed: () => _pickOne(context, suggestions),
                  ),
                ],
              ),
      );

  Widget _suggestion(BuildContext context, GameSuggestion suggestion) => PlayerStatisticsRow(
        leading: _GameImage(suggestion: suggestion, size: 56),
        title: suggestion.boardGame.name,
        subtitle: _describe(suggestion),
        onTap: () => _play(context, suggestion),
      );

  Future<void> _pickOne(BuildContext context, List<GameSuggestion> suggestions) async {
    var suggestion = pickRandomSuggestion(suggestions);
    final isAccepted = await showDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: Text(suggestion.boardGame.name, textAlign: TextAlign.center),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _GameImage(suggestion: suggestion, size: 160),
              const SizedBox(height: Dimensions.standardSpacing),
              Text(_describe(suggestion), textAlign: TextAlign.center),
            ],
          ),
          actions: [
            if (suggestions.length > 1)
              TextButton(
                onPressed: () => setDialogState(
                  () => suggestion = pickRandomSuggestion(suggestions, except: suggestion),
                ),
                child: const Text(
                  AppText.suggestionsAnother,
                  style: TextStyle(color: AppColors.accentColor),
                ),
              ),
            TextButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text(
                AppText.suggestionsPlay,
                style: TextStyle(color: AppColors.accentColor),
              ),
            ),
          ],
        ),
      ),
    );
    if ((isAccepted ?? false) && context.mounted) {
      await _play(context, suggestion);
    }
  }

  Future<void> _play(BuildContext context, GameSuggestion suggestion) => Navigator.pushNamed(
        context,
        PlayNowArguments.route,
        arguments: PlayNowArguments(
          boardGame: suggestion.boardGame,
          players: _criteria.playerIds
              .map((playerId) => widget.playersStore.playersById[playerId])
              .nonNulls
              .toList(),
          expansionIds: {
            if (suggestion.neededExpansions.isNotEmpty) suggestion.neededExpansions.first.id,
          },
        ),
      );

  Future<void> _pickOtherPlayer(BuildContext context, List<Player> players) async {
    final player = await Navigator.push<Player>(
      context,
      MaterialPageRoute<Player>(
        settings: const RouteSettings(name: SearchSelectionPage.playersPageRoute),
        builder: (_) => SearchSelectionPage<Player>(
          title: AppText.playersComparisonPickPlayer,
          searchHint: AppText.playerPageSearchHintText,
          items: players,
          nameOf: (player) => player.name ?? '',
          leadingOf: (player) => PlayerStatisticsAvatar(player: player),
        ),
      ),
    );
    if (player != null && mounted) {
      _togglePlayer(player);
    }
  }

  void _togglePlayer(Player player) {
    final playerIds = {..._criteria.playerIds};
    if (!playerIds.remove(player.id)) {
      playerIds.add(player.id);
    }
    _update(_criteria.copyWith(playerIds: playerIds));
  }

  void _update(SuggestionCriteria criteria) => setState(() => _criteria = criteria);

  Widget _toggle(
    String label, {
    required bool isActive,
    required SuggestionCriteria Function() toggled,
  }) =>
      InkWell(
        onTap: () => _update(toggled()),
        child: StatsFilterChip(
          label: label,
          isActive: isActive,
          icon: isActive ? Icons.check_box : Icons.check_box_outline_blank,
        ),
      );

  String _describe(GameSuggestion suggestion) {
    final minPlayers = suggestion.minPlayers;
    final maxPlayers = suggestion.maxPlayers;
    final minutes = suggestion.minutes;
    return [
      [
        if (minutes == null)
          AppText.suggestionsUnknownTime
        else
          sprintf(
            suggestion.isMeasured
                ? AppText.suggestionsMeasuredTimeFormat
                : AppText.suggestionsBoxTimeFormat,
            [_formatMinutes(minutes)],
          ),
        if (minPlayers != null && maxPlayers != null)
          sprintf(
            AppText.playStatsFilterPlayersTextFormat,
            [minPlayers == maxPlayers ? '$minPlayers' : '$minPlayers-$maxPlayers'],
          ),
      ].join(', '),
      if (suggestion.neededExpansions.isNotEmpty)
        sprintf(
          AppText.suggestionsNeedsExpansionFormat,
          [suggestion.neededExpansions.first.name],
        ),
      _describeHistory(suggestion),
    ].join('\n');
  }

  String _describeHistory(GameSuggestion suggestion) {
    if (suggestion.playsTogether > 0) {
      return sprintf(AppText.suggestionsLastPlayedFormat, [
        formatPlays(suggestion.playsTogether),
        suggestion.lastPlayedTogether.toDaysAgo(),
      ]);
    }

    final experts = suggestion.playsByPlayerId.keys
        .map((playerId) => widget.playersStore.playersById[playerId]?.name)
        .nonNulls
        .join(', ');
    return experts.isEmpty
        ? AppText.suggestionsNobodyPlayed
        : sprintf(AppText.suggestionsNeverTogetherFormat, [experts]);
  }

  String _formatMinutes(int minutes) =>
      (minutes * Duration.secondsPerMinute).toPlaytimeDuration(showSeconds: false);

  String _guestsLabel(int guests) => guests == 0
      ? AppText.suggestionsNoGuests
      : sprintf(AppText.suggestionsGuestsFormat, [guests]);

  String _timeLabel(int minutes) => minutes == 0
      ? AppText.suggestionsAnyTime
      : sprintf(AppText.suggestionsMaxTimeFormat, [_formatMinutes(minutes)]);

  String _playTypeLabel(PlayType type) => switch (type) {
        PlayType.all => AppText.playStatsFilterTypeAll,
        PlayType.competitive => AppText.playStatsFilterTypeCompetitive,
        PlayType.coop => AppText.playStatsFilterTypeCoop,
      };

  String _complexityLabel(GameComplexity complexity) => switch (complexity) {
        GameComplexity.any => AppText.suggestionsAnyComplexity,
        GameComplexity.light => AppText.suggestionsLight,
        GameComplexity.medium => AppText.suggestionsMedium,
        GameComplexity.heavy => AppText.suggestionsHeavy,
      };

  String _sortLabel(SuggestionsSort sort) => switch (sort) {
        SuggestionsSort.longestAgo => AppText.suggestionsSortLongestAgo,
        SuggestionsSort.mostPlayedTogether => AppText.playerGamesSortByPlays,
        SuggestionsSort.shortest => AppText.suggestionsSortShortest,
        SuggestionsSort.longest => AppText.playsSortLongest,
        SuggestionsSort.bestRated => AppText.suggestionsSortBestRated,
        SuggestionsSort.name => AppText.playerGamesSortByName,
      };
}

class _GameImage extends StatelessWidget {
  const _GameImage({required this.suggestion, required this.size});

  final GameSuggestion suggestion;
  final double size;

  @override
  Widget build(BuildContext context) => SizedBox.square(
        dimension: size,
        child: IgnorePointer(
          child: BoardGameTile(
            id: suggestion.boardGame.id,
            imageUrl: suggestion.boardGame.thumbnailUrl ?? '',
            heroTag: 'suggestion$size',
          ),
        ),
      );
}
