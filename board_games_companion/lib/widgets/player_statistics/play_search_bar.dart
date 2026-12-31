import 'package:flutter/material.dart';
import 'package:sprintf/sprintf.dart';

import '../../common/app_icons.dart';
import '../../common/app_text.dart';
import '../../common/app_theme.dart';
import '../../common/dimensions.dart';
import '../../models/hive/board_game_details.dart';
import '../../models/hive/player.dart';
import '../../models/play_search.dart';
import '../common/bgc_search_field.dart';
import '../player/player_title.dart';
import 'play_stats_filter_bar.dart';
import 'player_statistics_row.dart';
import 'search_selection_page.dart';

/// Search, filters and sorting for a list of plays. The filters are folded until needed.
class PlaySearchBar extends StatefulWidget {
  const PlaySearchBar({
    required this.search,
    required this.onChanged,
    required this.numberOfResults,
    required this.numberOfPlays,
    required this.players,
    this.playedGames = const [],
    this.firstYear,
    this.hasGameFilter = true,
    this.hasNotesAndExpansions = true,
    this.moreFilters = const [],
    this.numberOfMoreFilters = 0,
    this.onCleared,
    this.summary,
    super.key,
  });

  final PlaySearch search;
  final ValueChanged<PlaySearch> onChanged;
  final int numberOfResults;
  final int numberOfPlays;
  final List<Player> players;
  final List<BoardGameDetails> playedGames;
  final int? firstYear;
  final bool hasGameFilter;

  /// The plays of friends from BGG have neither.
  final bool hasNotesAndExpansions;

  /// Filters that aren't part of the [search], with how many of them are active.
  final List<Widget> moreFilters;
  final int numberOfMoreFilters;

  /// Called together with [onChanged] when all filters are removed.
  final VoidCallback? onCleared;

  /// Replaces the number of plays below the filters.
  final String? summary;

  @override
  State<PlaySearchBar> createState() => _PlaySearchBarState();
}

class _PlaySearchBarState extends State<PlaySearchBar> {
  late final _searchController = TextEditingController(text: widget.search.query);
  bool _isExpanded = false;

  PlaySearch get _search => widget.search;
  int get _numberOfFilters => _search.numberOfFilters + widget.numberOfMoreFilters;
  bool get _isActive => _search.isActive || widget.numberOfMoreFilters > 0;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          BgcSearchField(
            controller: _searchController,
            hintText: widget.hasGameFilter
                ? AppText.playSearchHint
                : AppText.playSearchWithoutGameHint,
            onChanged: (query) => widget.onChanged(_search.copyWith(query: query)),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: Dimensions.standardSpacing),
            child: Wrap(
              spacing: Dimensions.standardSpacing,
              runSpacing: Dimensions.standardSpacing,
              children: [
                InkWell(
                  onTap: () => setState(() => _isExpanded = !_isExpanded),
                  child: StatsFilterChip(
                    label: _numberOfFilters == 0
                        ? AppText.playSearchFilters
                        : sprintf(AppText.playSearchFiltersFormat, [_numberOfFilters]),
                    isActive: _numberOfFilters > 0,
                    icon: _isExpanded ? AppIcons.fold : AppIcons.filters,
                  ),
                ),
                StatsFilterMenu<PlaysSort>(
                  value: _search.sort,
                  label: playsSortLabel(_search.sort),
                  options: {for (final sort in PlaysSort.values) sort: playsSortLabel(sort)},
                  onSelected: (sort) => widget.onChanged(_search.copyWith(sort: sort)),
                ),
                if (_isActive)
                  InkWell(
                    onTap: () {
                      _searchController.clear();
                      widget.onCleared?.call();
                      widget.onChanged(PlaySearch(sort: _search.sort));
                    },
                    child: StatsFilterChip(
                      label: AppText.playStatsFilterClear,
                      icon: AppIcons.close,
                    ),
                  ),
              ],
            ),
          ),
          if (_isExpanded)
            PlayStatsFilterBar(
              filter: _search.filter,
              playedGames: widget.playedGames,
              firstYear: widget.firstYear,
              hasGameFilter: widget.hasGameFilter,
              // The button above clears everything
              canClear: false,
              onChanged: (filter) => widget.onChanged(_search.copyWith(filter: filter)),
              additionalFilters: _additionalFilters(context),
            ),
          Padding(
            padding: const EdgeInsets.all(Dimensions.standardSpacing),
            child: Text(
              widget.numberOfResults == 0
                  ? AppText.playStatsNoResults
                  : widget.summary ??
                      (_isActive
                          ? sprintf(
                              AppText.playSearchResultsFormat,
                              [widget.numberOfResults, formatPlays(widget.numberOfPlays)],
                            )
                          : formatPlays(widget.numberOfPlays)),
              style: AppTheme.theme.textTheme.titleMedium,
            ),
          ),
        ],
      );

  List<Widget> _additionalFilters(BuildContext context) => [
        for (final player in widget.players)
          if (_search.playerIds.contains(player.id))
            _removableChip(
              sprintf(AppText.playerPlaysWithFormat, [player.name ?? '']),
              () => _search.copyWith(playerIds: {..._search.playerIds}..remove(player.id)),
            ),
        InkWell(
          onTap: () async {
            final player = await _pickPlayer(
              context,
              widget.players
                  .where((player) => !_search.playerIds.contains(player.id))
                  .toList(),
            );
            if (player != null) {
              widget.onChanged(
                _search.copyWith(playerIds: {..._search.playerIds, player.id}),
              );
            }
          },
          child: StatsFilterChip(
            label: AppText.playSearchAddPlayer,
            icon: AppIcons.invite,
          ),
        ),
        if (_winnerName != null)
          _removableChip(
            sprintf(AppText.playSearchWonByFormat, [_winnerName]),
            () => _search.copyWith(winnerId: () => null),
          )
        else
          InkWell(
            onTap: () async {
              final player = await _pickPlayer(context, widget.players);
              if (player != null) {
                widget.onChanged(_search.copyWith(winnerId: () => player.id));
              }
            },
            child: StatsFilterChip(
              label: AppText.playSearchWinner,
              icon: AppIcons.trophy,
            ),
          ),
        if (widget.hasNotesAndExpansions) ...[
          _toggle(
            AppText.playSearchWithExpansions,
            isActive: _search.isOnlyWithExpansions,
            toggled: () =>
                _search.copyWith(isOnlyWithExpansions: !_search.isOnlyWithExpansions),
          ),
          _toggle(
            AppText.playSearchWithNotes,
            isActive: _search.isOnlyWithNotes,
            toggled: () => _search.copyWith(isOnlyWithNotes: !_search.isOnlyWithNotes),
          ),
        ],
        ...widget.moreFilters,
      ];

  String? get _winnerName {
    for (final player in widget.players) {
      if (player.id == _search.winnerId) {
        return player.name ?? '';
      }
    }

    return null;
  }

  Widget _removableChip(String label, PlaySearch Function() removed) => InkWell(
        onTap: () => widget.onChanged(removed()),
        child: StatsFilterChip(label: label, isActive: true, icon: AppIcons.close),
      );

  Widget _toggle(
    String label, {
    required bool isActive,
    required PlaySearch Function() toggled,
  }) =>
      InkWell(
        onTap: () => widget.onChanged(toggled()),
        child: StatsFilterChip(
          label: label,
          isActive: isActive,
          icon: isActive ? AppIcons.checked : AppIcons.unchecked,
        ),
      );

  Future<Player?> _pickPlayer(BuildContext context, List<Player> players) =>
      Navigator.push<Player>(
        context,
        MaterialPageRoute<Player>(
          settings: const RouteSettings(name: SearchSelectionPage.playersPageRoute),
          builder: (_) => SearchSelectionPage<Player>(
            title: AppText.playersComparisonPickPlayer,
            searchHint: AppText.playerPageSearchHintText,
            items: players,
            nameOf: (player) => player.name ?? '',
            leadingOf: (player) => PlayerTitleAvatar(player: player, size: 40),
          ),
        ),
      );
}

String playsSortLabel(PlaysSort sort) => switch (sort) {
      PlaysSort.newest => AppText.playsSortNewest,
      PlaysSort.oldest => AppText.playsSortOldest,
      PlaysSort.longest => AppText.playsSortLongest,
      PlaysSort.highestScore => AppText.playsSortHighestScore,
      PlaysSort.game => AppText.playsSortGame,
    };
