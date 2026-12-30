import 'package:collection/collection.dart';
import 'package:flutter/material.dart';
import 'package:flutter_mobx/flutter_mobx.dart';
import 'package:sprintf/sprintf.dart';

import '../../common/app_icons.dart';
import '../../common/app_text.dart';
import '../../common/app_theme.dart';
import '../../common/dimensions.dart';
import '../../models/community/community_models.dart';
import '../../models/community/game_champion.dart';
import '../../stores/community_plays_store.dart';
import '../../stores/community_store.dart';
import '../../utilities/game_champions_calculator.dart';
import '../../utilities/game_comparison_calculator.dart';
import '../../widgets/common/page_container.dart';
import '../../widgets/player_statistics/play_stats_filter_bar.dart';
import '../../widgets/player_statistics/player_statistics_row.dart';
import '../../widgets/player_statistics/statistics_card.dart';
import 'champion_widgets.dart';
import 'community_widgets.dart';

enum _Sort {
  winRate,
  plays,
  best,
  average,
  name;

  String get label => switch (this) {
        _Sort.winRate => AppText.gameCompareSortWinRate,
        _Sort.plays => AppText.gameCompareSortPlays,
        _Sort.best => AppText.gameCompareSortBest,
        _Sort.average => AppText.gameCompareSortAverage,
        _Sort.name => AppText.gameCompareSortName,
      };
}

Future<void> openGameComparison(
  BuildContext context, {
  required CommunityStore store,
  required CommunityPlaysStore playsStore,
  required String gameName,
  String? communityId,
}) =>
    Navigator.push<void>(
      context,
      MaterialPageRoute<void>(
        settings: const RouteSettings(name: GameComparisonPage.pageRoute),
        builder: (_) => GameComparisonPage(
          store: store,
          playsStore: playsStore,
          gameName: gameName,
          communityId: communityId,
        ),
      ),
    );

/// How the members of a community do at one game.
class GameComparisonPage extends StatefulWidget {
  const GameComparisonPage({
    required this.store,
    required this.playsStore,
    required this.gameName,
    this.communityId,
    super.key,
  });

  static const String pageRoute = '/gameComparison';

  final CommunityStore store;
  final CommunityPlaysStore playsStore;
  final String gameName;

  /// The first community when null.
  final String? communityId;

  @override
  State<GameComparisonPage> createState() => _GameComparisonPageState();
}

class _GameComparisonPageState extends State<GameComparisonPage> with CommunityActions {
  static const double _avatarSize = 40;

  late String? _communityId = widget.communityId ?? widget.store.communities.firstOrNull?.id;
  _Sort _sort = _Sort.winRate;

  /// Null for all time.
  int? _year;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load() async {
    final communityId = _communityId;
    if (mounted && communityId != null) {
      await run(() => widget.playsStore.load(communityId));
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(widget.gameName, style: AppTheme.titleTextStyle)),
        body: SafeArea(
          child: PageContainer(
            child: Observer(
              builder: (context) {
                final communities = widget.store.communities.toList();
                final community =
                    communities.firstWhereOrNull((community) => community.id == _communityId);
                final plays = widget.playsStore.of(_communityId ?? '')?.plays ?? const [];
                final records = _sorted(compareAtGame(
                  plays.where((play) => _year == null || play.year == _year),
                  widget.gameName,
                ));
                final myPosition =
                    records.indexWhere((record) => record.user.id == widget.store.me?.id);
                return ListView(
                  children: [
                    if (isBusy) const LinearProgressIndicator(),
                    const SizedBox(height: Dimensions.standardSpacing),
                    CommunityFilters(
                      children: [
                        if (communities.length > 1)
                          StatsFilterMenu<String?>(
                            value: _communityId,
                            label: community?.name ?? '',
                            icon: AppIcons.community,
                            options: {
                              for (final community in communities) community.id: community.name,
                            },
                            onSelected: (communityId) {
                              setState(() => _communityId = communityId);
                              _load();
                            },
                          ),
                        CrownYearMenu(
                          year: _year,
                          years: plays.map((play) => play.year),
                          isAllTimeByDefault: true,
                          onSelected: (year) => setState(() => _year = year),
                        ),
                        StatsFilterMenu<_Sort>(
                          value: _sort,
                          label: _sort.label,
                          icon: AppIcons.sort,
                          options: {for (final sort in _Sort.values) sort: sort.label},
                          onSelected: (sort) => setState(() => _sort = sort),
                        ),
                      ],
                    ),
                    StatisticsCard(
                      title: community?.name ?? '',
                      count: records.length,
                      children: [
                        Text(
                          records.isEmpty
                              ? AppText.gameCompareNone
                              : [
                                  if (myPosition >= 0)
                                    sprintf(
                                      AppText.gameCompareMineFormat,
                                      [myPosition + 1, records.length],
                                    ),
                                  AppText.gameCompareHint,
                                ].join('\n'),
                          style: AppTheme.theme.textTheme.titleMedium,
                        ),
                        for (final (index, record) in records.indexed)
                          _row(context, record, hasSeparator: index < records.length - 1),
                      ],
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      );

  Widget _row(BuildContext context, GameRecord record, {required bool hasSeparator}) {
    final user = widget.store.user(record.user.id) ?? record.user;
    final champion = widget.playsStore
        .of(_communityId!)
        ?.championsByYear[_year]?[championKeyOf(widget.gameName)];
    return PlayerStatisticsRow(
      leading: champion?.user.id == user.id
          ? CrownedAvatar(user: user, size: _avatarSize)
          : CommunityUserAvatar(user: user),
      title: user.id == widget.store.me?.id ? '${user.name} (${AppText.communityYou})' : user.name,
      subtitle: [
        if (record.record.hasPlays)
          formatWinsOutOf(record.record)
        else
          formatPlays(record.plays),
        if (record.average != null)
          sprintf(
            AppText.gameCompareScoresFormat,
            [_points(record.average!), _points(record.best!)],
          ),
      ].join('\n'),
      value: record.record.hasPlays ? formatWinRate(record.record) : '',
      hasSeparator: hasSeparator,
      onTap: () => _showPlays(context, user, record),
    );
  }

  Future<void> _showPlays(BuildContext context, CommunityUser user, GameRecord record) =>
      showPlaysOf(
        context,
        widget.playsStore.of(_communityId!)!.plays,
        GameChampion(
          user: user,
          gameName: widget.gameName,
          record: record.record,
          year: _year,
        ),
      );

  /// They come sorted by win rate.
  List<GameRecord> _sorted(List<GameRecord> records) => switch (_sort) {
        _Sort.winRate => records,
        _Sort.plays => records.sortedBy<num>((record) => -record.plays),
        _Sort.best => records.sortedBy<num>((record) => _rank(record, record.best)),
        _Sort.average => records.sortedBy<num>((record) => _rank(record, record.average)),
        _Sort.name => records.sortedBy((record) => record.user.name.toLowerCase()),
      };

  /// The best points come first, whoever has none last.
  double _rank(GameRecord record, double? points) =>
      points == null ? double.infinity : (record.isLowest ? points : -points);

  String _points(double points) =>
      points == points.roundToDouble() ? points.toStringAsFixed(0) : points.toStringAsFixed(1);
}
