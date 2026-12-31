import 'package:collection/collection.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:sprintf/sprintf.dart';

import '../../common/app_colors.dart';
import '../../common/app_icons.dart';
import '../../common/app_text.dart';
import '../../common/app_theme.dart';
import '../../common/dimensions.dart';
import '../../extensions/string_extensions.dart';
import '../../utilities/bg_stats_matching.dart';
import '../../widgets/common/app_icon.dart';
import '../../widgets/common/bgc_search_field.dart';
import '../../widgets/common/page_container.dart';
import '../../widgets/common/section_tab_bar.dart';
import '../../widgets/player_statistics/play_stats_filter_bar.dart';
import '../../widgets/player_statistics/player_statistics_row.dart';
import '../../widgets/player_statistics/search_selection_page.dart';

enum BgStatsPart {
  players,
  games,
  plays;

  String get title => switch (this) {
        players => AppText.bgStatsPartPlayers,
        games => AppText.bgStatsPartGames,
        plays => AppText.bgStatsPartPlays,
      };

  String describe(BgStatsMatching matching) {
    String known(Set<String> ids, Map<String, BgStatsEntry> found) {
      final numberOfKnown = ids.where(found.containsKey).length;
      return sprintf(AppText.bgStatsKnownFormat, [numberOfKnown, ids.length - numberOfKnown]);
    }

    return switch (this) {
      players => [
          known(matching.playerIds, matching.players),
          if (matching.guessedPlayers.isNotEmpty)
            sprintf(AppText.bgStatsToCheckFormat, [matching.guessedPlayers.length]),
        ].join(', '),
      games => known(matching.gameIds, matching.games),
      plays => sprintf(AppText.bgStatsExistingFormat, [matching.existingPlays.length]),
    };
  }

  /// Games are found by their number on BGG, only players often have another name.
  bool needsCheck(BgStatsMatching matching) =>
      this == players &&
      (matching.guessedPlayers.isNotEmpty ||
          matching.playerIds.any((id) =>
              !matching.players.containsKey(id) && !matching.pickedPlayers.containsKey(id)));
}

/// Shows what Board Game Stats has already, and lets the user correct it.
class BgStatsMatchingPage extends StatefulWidget {
  const BgStatsMatchingPage({
    required this.matching,
    this.initialPart = BgStatsPart.players,
    super.key,
  });

  static const String pageRoute = '/bgStatsMatching';

  final BgStatsMatching matching;
  final BgStatsPart initialPart;

  @override
  State<BgStatsMatchingPage> createState() => _BgStatsMatchingPageState();
}

class _BgStatsMatchingPageState extends State<BgStatsMatchingPage> {
  static const BgStatsEntry _newEntry = BgStatsEntry({'id': -1, 'uuid': ''});

  final _searchController = TextEditingController();
  bool _isOnlyOpen = false;

  BgStatsMatching get _matching => widget.matching;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => DefaultTabController(
        length: BgStatsPart.values.length,
        initialIndex: widget.initialPart.index,
        child: Scaffold(
          appBar: AppBar(
            title: Text(AppText.bgStatsMatchTitle, style: AppTheme.titleTextStyle),
            bottom: SectionTabBar(
              titles: [for (final part in BgStatsPart.values) part.title],
            ),
          ),
          body: SafeArea(
            child: PageContainer(
              child: Column(
                children: [
                  BgcSearchField(
                    controller: _searchController,
                    hintText: AppText.bgStatsSearch,
                    onChanged: (_) => setState(() {}),
                  ),
                  Expanded(
                    child: ListenableBuilder(
                      listenable: _matching,
                      builder: (context, _) => TabBarView(
                        children: [
                          _entries(
                            hint: AppText.bgStatsPlayersHint,
                            ids: _matching.playerIds,
                            nameOf: _playerName,
                            found: _matching.players,
                            onTap: _pickPlayer,
                          ),
                          _entries(
                            hint: AppText.bgStatsGamesHint,
                            ids: _matching.gameIds,
                            nameOf: _gameName,
                            found: _matching.games,
                            onTap: _pickGame,
                          ),
                          _plays(),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );

  String _playerName(String id) => _matching.playersById[id]?.name ?? '?';

  String _gameName(String id) => _matching.boardGamesById[id]?.name ?? '?';

  bool _isGuess(String id) => _matching.guessedPlayers.contains(id);

  Widget _hint(String text) => Padding(
        padding: const EdgeInsets.symmetric(vertical: Dimensions.standardSpacing),
        child: Text(text, style: AppTheme.theme.textTheme.titleMedium),
      );

  /// What needs a look is at the top.
  Widget _entries({
    required String hint,
    required Set<String> ids,
    required String Function(String id) nameOf,
    required Map<String, BgStatsEntry> found,
    required void Function(String id) onTap,
  }) {
    int rankOf(String id) => _isGuess(id)
        ? 0
        : found.containsKey(id)
            ? 2
            : 1;
    final shown = ids
        .where((id) =>
            (!_isOnlyOpen || rankOf(id) < 2) &&
            matchesSearchQuery('${nameOf(id)} ${found[id]?.name ?? ''}', _searchController.text))
        .sorted((id, other) {
      final byRank = rankOf(id).compareTo(rankOf(other));
      return byRank != 0
          ? byRank
          : normalizeName(nameOf(id)).compareTo(normalizeName(nameOf(other)));
    });
    return ListView.builder(
      padding: const EdgeInsets.symmetric(horizontal: Dimensions.doubleStandardSpacing),
      itemCount: shown.length + 1,
      itemBuilder: (_, index) {
        if (index == 0) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _hint(hint),
              InkWell(
                onTap: () => setState(() => _isOnlyOpen = !_isOnlyOpen),
                child: StatsFilterChip(
                  label: AppText.bgStatsOnlyOpen,
                  isActive: _isOnlyOpen,
                  icon: _isOnlyOpen ? AppIcons.checked : AppIcons.unchecked,
                ),
              ),
              if (shown.isEmpty) _hint(AppText.playStatsNoResults),
            ],
          );
        }

        final id = shown[index - 1];
        final entry = found[id];
        return PlayerStatisticsRow(
          title: nameOf(id),
          subtitle: entry == null
              ? AppText.bgStatsIsNew
              : sprintf(AppText.bgStatsIsFormat, [entry.name]),
          value: _isGuess(id) ? AppText.bgStatsToCheck : '',
          valueColor: AppColors.accentColor,
          leading: AppIcon(
            entry == null || _isGuess(id) ? AppIcons.unchecked : AppIcons.checked,
            color: AppColors.accentColor,
          ),
          onTap: () => onTap(id),
        );
      },
    );
  }

  Widget _plays() {
    final dateFormat = DateFormat('d MMM y');
    final shown = _matching.playthroughs.reversed
        .where((play) =>
            _matching.existingPlays.containsKey(play.id) &&
            matchesSearchQuery(
              [_gameName(play.boardGameId), ...play.playerIds.map(_playerName)].join(' '),
              _searchController.text,
            ))
        .toList();
    return ListView.builder(
      padding: const EdgeInsets.symmetric(horizontal: Dimensions.doubleStandardSpacing),
      itemCount: shown.length + 1,
      itemBuilder: (_, index) {
        if (index == 0) {
          return _hint(shown.isEmpty ? AppText.bgStatsPlaysNone : AppText.bgStatsPlaysHint);
        }

        final play = shown[index - 1];
        final other = _matching.existingPlays[play.id]!;
        final otherNames = other.pointsByPlayer.keys
            .map((id) => _matching.backup.players.firstWhereOrNull((entry) => entry.id == id)?.name)
            .nonNulls
            .join(', ');
        return PlayerStatisticsRow(
          title: _gameName(play.boardGameId),
          subtitle: [
            '${dateFormat.format(play.startDate)}: ${play.playerIds.map(_playerName).join(', ')}',
            sprintf(
              AppText.bgStatsIsFormat,
              ['${dateFormat.format(other.date)}, $otherNames'],
            ),
          ].join('\n'),
          leading: AppIcon(
            _matching.isLeftOut(play.id) ? AppIcons.unchecked : AppIcons.checked,
            color: AppColors.accentColor,
          ),
          onTap: () => _matching.toggleSentAnyway(play.id),
        );
      },
    );
  }

  Future<void> _pickPlayer(String id) async {
    final entry = await _pick(_playerName(id), _matching.playersToPickFor(id));
    if (entry != null) {
      _matching.pickPlayer(id, entry == _newEntry ? null : entry.uuid);
    }
  }

  Future<void> _pickGame(String id) async {
    final entry = await _pick(
      _gameName(id),
      _matching.backup.games.sortedBy((entry) => normalizeName(entry.name)),
    );
    if (entry != null) {
      _matching.pickGame(id, entry == _newEntry ? null : entry.uuid);
    }
  }

  Future<BgStatsEntry?> _pick(String title, List<BgStatsEntry> entries) => Navigator.push(
        context,
        MaterialPageRoute<BgStatsEntry>(
          settings: const RouteSettings(name: SearchSelectionPage.playersPageRoute),
          builder: (_) => SearchSelectionPage<BgStatsEntry>(
            title: title,
            searchHint: AppText.bgStatsSearch,
            items: [_newEntry, ...entries],
            nameOf: (entry) => entry == _newEntry ? AppText.bgStatsIsNew : entry.name,
          ),
        ),
      );
}
