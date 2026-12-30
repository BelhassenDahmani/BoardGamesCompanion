import 'package:collection/collection.dart';
import 'package:flutter/material.dart';
import 'package:flutter_mobx/flutter_mobx.dart';
import 'package:sprintf/sprintf.dart';

import '../../common/app_icons.dart';
import '../../common/app_text.dart';
import '../../common/app_theme.dart';
import '../../common/dimensions.dart';
import '../../extensions/string_extensions.dart';
import '../../models/community/community_models.dart';
import '../../models/community/game_champion.dart';
import '../../models/community/shared_play.dart';
import '../../stores/community_plays_store.dart';
import '../../stores/community_store.dart';
import '../../utilities/game_champions_calculator.dart';
import '../../widgets/board_games/games_sliver.dart';
import '../../widgets/player_statistics/play_stats_filter_bar.dart';
import '../../widgets/player_statistics/player_statistics_row.dart';
import '../../widgets/player_statistics/statistics_card.dart';
import 'champion_widgets.dart';
import 'community_widgets.dart';
import 'game_comparison_page.dart';

enum _Sort { name, winRate, mostPlayed, closest }

/// Every competitive game of a community with its king or queen, or whoever is the closest to the
/// crown.
class CrownsTab extends StatefulWidget {
  const CrownsTab({
    required this.store,
    required this.playsStore,
    required this.communityId,
    required this.isBusy,
    required this.onRefresh,
    super.key,
  });

  final CommunityStore store;
  final CommunityPlaysStore playsStore;
  final String communityId;
  final bool isBusy;
  final Future<void> Function() onRefresh;

  @override
  State<CrownsTab> createState() => _CrownsTabState();
}

class _CrownsTabState extends State<CrownsTab> {
  static const double _avatarSize = 52;
  static const double _leaderWidth = 84;
  static const double _smallCrownSize = 14;

  /// Values of the filter besides the ids of the members.
  static const String _all = '';
  static const String _toTake = '-';

  final _searchController = TextEditingController();
  String _filter = _all;
  _Sort _sort = _Sort.name;

  /// Null for all time.
  int? _year = DateTime.now().year;

  CommunityPlays? _calculatedPlays;
  int? _calculatedYear;
  List<GameStanding> _standings = const [];

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Observer(
        builder: (context) {
          final plays = widget.playsStore.of(widget.communityId);
          final standings = plays == null ? const <GameStanding>[] : _standingsOf(plays);
          final myId = widget.store.me?.id;
          final crownsByUserId = groupBy(
            standings.where((standing) => standing.hasChampion),
            (GameStanding standing) => standing.best!.user.id,
          );
          final leaders = crownsByUserId.entries.sorted((entry, otherEntry) {
            final comparison = otherEntry.value.length.compareTo(entry.value.length);
            return comparison != 0
                ? comparison
                : _userOf(entry.value.first).name.compareTo(_userOf(otherEntry.value.first).name);
          });
          final shownStandings = _sorted(standings
              .where((standing) => switch (_filter) {
                    _all => true,
                    _toTake => !standing.hasChampion,
                    _ => standing.hasChampion && standing.best!.user.id == _filter,
                  })
              .where((standing) => matchesSearchQuery(
                    '${standing.gameName} ${standing.best == null ? '' : _userOf(standing).name}',
                    _searchController.text,
                  ))
              .toList());

          return CommunityScrollView(
            isBusy: widget.isBusy,
            onRefresh: widget.onRefresh,
            sliver: GamesSliver(
              maxDetailLines: 5,
              games: [for (final standing in shownStandings) _entry(context, plays!, standing)],
            ),
            children: [
              if (leaders.isNotEmpty)
                StatisticsCard(
                  title: '${AppText.crownsLeaderboard} ${_year ?? AppText.crownsAllTime}',
                  children: [
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          for (final leader in leaders)
                            _leader(_userOf(leader.value.first), leader.value.length),
                        ],
                      ),
                    ),
                  ],
                ),
              SearchFilters(
                controller: _searchController,
                hintText: AppText.playerGamesSearchHint,
                onChanged: (_) => setState(() {}),
                filters: CommunityFilters(
                children: [
                  CrownYearMenu(
                    year: _year,
                    years: plays?.years ?? const [],
                    onSelected: (year) => setState(() {
                      _year = year;
                      _filter = _all;
                    }),
                  ),
                  StatsFilterMenu<String>(
                    value: _filter,
                    label: switch (_filter) {
                      _all => AppText.crownsAll,
                      _toTake => AppText.crownsToTake,
                      _ when _filter == myId => AppText.crownsMine,
                      _ => _nameOf(leaders, _filter),
                    },
                    isActive: _filter != _all,
                    options: {
                      _all: AppText.crownsAll,
                      if (myId != null) myId: AppText.crownsMine,
                      _toTake: AppText.crownsToTake,
                      for (final leader in leaders)
                        if (leader.key != myId) leader.key: _userOf(leader.value.first).name,
                    },
                    onSelected: (filter) => setState(() => _filter = filter),
                  ),
                  StatsFilterMenu<_Sort>(
                    value: _sort,
                    label: _sortLabel(_sort),
                    icon: AppIcons.sort,
                    options: {for (final sort in _Sort.values) sort: _sortLabel(sort)},
                    onSelected: (sort) => setState(() => _sort = sort),
                  ),
                  const GamesLayoutMenu(),
                ],
              ),
              ),
              Padding(
                padding: const EdgeInsets.all(Dimensions.standardSpacing),
                child: Text(
                  standings.isEmpty
                      ? AppText.crownsNone
                      : '${sprintf(AppText.crownsCountFormat, [
                            shownStandings.length,
                            shownStandings.where((standing) => standing.hasChampion).length,
                          ])}\n${AppText.championHint}',
                  style: AppTheme.theme.textTheme.titleMedium,
                ),
              ),
            ],
          );
        },
      );

  Widget _leader(CommunityUser user, int crowns) => InkWell(
        onTap: () => setState(() => _filter = _filter == user.id ? _all : user.id),
        child: SizedBox(
          width: _leaderWidth,
          child: Column(
            children: [
              CrownedAvatar(user: user, size: _avatarSize),
              const SizedBox(height: Dimensions.halfStandardSpacing),
              Text(
                user.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTheme.theme.textTheme.bodyMedium,
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                spacing: Dimensions.halfStandardSpacing,
                children: [const CrownIcon(size: _smallCrownSize), Text('$crowns')],
              ),
            ],
          ),
        ),
      );

  GameEntry _entry(BuildContext context, CommunityPlays plays, GameStanding standing) {
    final best = standing.best;
    final name = best == null ? '' : _userOf(standing).name;
    final previous = standing.previousChampion;
    return GameEntry(
      id: standing.gameId,
      name: standing.gameName,
      imageUrl: widget.playsStore.photoOf(
        standing.gameName,
        gameId: standing.gameId,
        playPhoto: standing.imageUrl,
      ),
      badge: standing.hasChampion ? CrownedAvatar(user: _userOf(standing)) : null,
      hasBadgeBox: false,
      value: standing.hasChampion ? name : '',
      details: [
        if (standing.hasChampion)
          sprintf(AppText.crownsKingFormat, [
            formatWinRate(best!.record),
            formatWinsOutOf(best.record),
          ])
        else ...[
          AppText.championNobody,
          if (best == null)
            sprintf(AppText.crownsNotPlayedFormat, [_year!])
          else if (standing.missingWins == 1)
            sprintf(AppText.crownsClosestOneFormat, [name])
          else
            sprintf(AppText.crownsClosestFormat, [name, standing.missingWins]),
        ],
        if (previous != null)
          sprintf(AppText.crownsPreviousFormat, [
            _year! - 1,
            (widget.store.user(previous.user.id) ?? previous.user).name,
          ]),
      ].join('\n'),
      onTap: () => best == null
          ? openGameComparison(
              context,
              store: widget.store,
              playsStore: widget.playsStore,
              communityId: widget.communityId,
              gameName: standing.gameName,
            )
          : showPlaysOf(context, plays.plays, best),
    );
  }

  /// With the photo, which the plays don't have.
  CommunityUser _userOf(GameStanding standing) =>
      widget.store.user(standing.best!.user.id) ?? standing.best!.user;

  String _nameOf(List<MapEntry<String, List<GameStanding>>> leaders, String userId) {
    final leader = leaders.firstWhereOrNull((leader) => leader.key == userId);
    return leader == null ? AppText.crownsAll : _userOf(leader.value.first).name;
  }

  List<GameStanding> _standingsOf(CommunityPlays plays) {
    if (!identical(plays, _calculatedPlays) || _year != _calculatedYear) {
      _calculatedPlays = plays;
      _calculatedYear = _year;
      _standings = calculateGameStandings(
        plays.plays,
        _year,
        hasUnplayedGames: _year == DateTime.now().year,
      );
    }

    return _standings;
  }

  /// They come sorted by name.
  List<GameStanding> _sorted(List<GameStanding> standings) => switch (_sort) {
        // The crowns that somebody wears come first
        _Sort.name => [
            ...standings.where((standing) => standing.hasChampion),
            ...standings.where((standing) => !standing.hasChampion),
          ],
        _Sort.winRate =>
          standings.sortedBy<num>((standing) => -(standing.best?.record.winRate ?? 0)),
        _Sort.mostPlayed => standings.sortedBy<num>((standing) => -standing.plays),
        _Sort.closest => standings.sortedBy<num>((standing) => standing.missingWins),
      };

  String _sortLabel(_Sort sort) => switch (sort) {
        _Sort.name => AppText.crownsSortName,
        _Sort.winRate => AppText.crownsSortWinRate,
        _Sort.mostPlayed => AppText.playerGamesSortByPlays,
        _Sort.closest => AppText.crownsSortClosest,
      };
}
