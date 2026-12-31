import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:collection/collection.dart';
import 'package:file_picker/file_picker.dart';
import 'package:fimber/fimber.dart';
import 'package:flutter/material.dart';
import 'package:flutter_mobx/flutter_mobx.dart';
import 'package:intl/intl.dart';
import 'package:share_plus/share_plus.dart';
import 'package:sprintf/sprintf.dart';

import '../../common/app_colors.dart';
import '../../common/app_icons.dart';
import '../../common/app_text.dart';
import '../../common/app_theme.dart';
import '../../common/dimensions.dart';
import '../../extensions/string_extensions.dart';
import '../../models/hive/playthrough.dart';
import '../../models/play_stats_filter.dart';
import '../../services/file_service.dart';
import '../../stores/board_games_store.dart';
import '../../stores/player_extras_store.dart';
import '../../stores/players_store.dart';
import '../../stores/playthroughs_store.dart';
import '../../stores/scores_store.dart';
import '../../utilities/bg_stats_exporter.dart';
import '../../widgets/common/app_icon.dart';
import '../../widgets/common/bgc_search_field.dart';
import '../../widgets/common/elevated_icon_button.dart';
import '../../widgets/common/page_container.dart';
import '../../widgets/player_statistics/play_stats_filter_bar.dart';
import '../../widgets/player_statistics/player_statistics_row.dart';
import '../../widgets/player_statistics/statistics_card.dart';

/// Makes a file with the plays of this phone for the app Board Game Stats.
class BgStatsExportPage extends StatefulWidget {
  const BgStatsExportPage({
    required this.playersStore,
    required this.playthroughsStore,
    required this.scoresStore,
    required this.boardGamesStore,
    required this.extrasStore,
    required this.fileService,
    super.key,
  });

  static const String pageRoute = '/bgStatsExport';

  final PlayersStore playersStore;
  final PlaythroughsStore playthroughsStore;
  final ScoresStore scoresStore;
  final BoardGamesStore boardGamesStore;
  final PlayerExtrasStore extrasStore;
  final FileService fileService;

  @override
  State<BgStatsExportPage> createState() => _BgStatsExportPageState();
}

/// The two files are the same inside. Board Game Stats asks who is who for the second one.
enum _Target {
  empty('json'),
  used('bgsplay');

  const _Target(this.extension);

  final String extension;

  String get title => switch (this) {
        empty => AppText.bgStatsEmpty,
        used => AppText.bgStatsUsed,
      };

  String get hint => switch (this) {
        empty => AppText.bgStatsEmptyHint,
        used => AppText.bgStatsUsedHint,
      };
}

class _BgStatsExportPageState extends State<BgStatsExportPage> {
  /// Enough to see whether everything arrives.
  static const int _numberOfTestPlays = 3;

  final _searchController = TextEditingController();
  _Target _target = _Target.empty;
  PlayStatsFilter _filter = const PlayStatsFilter();
  bool _isOnlyMine = false;
  bool _isBusy = false;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  /// Newest first.
  List<Playthrough> _findPlays() {
    final now = DateTime.now();
    final gamesById = widget.boardGamesStore.allBoardGamesMap;
    final playersById = widget.playersStore.playersById;
    final myId = widget.extrasStore.myPlayerId;
    return widget.playthroughsStore.finishedPlaythroughs.where((playthrough) {
      final game = gamesById[playthrough.boardGameId];
      return game != null &&
          _filter.matches(playthrough, game, now) &&
          (!_isOnlyMine || playthrough.playerIds.contains(myId)) &&
          matchesSearchQuery(
            [
              game.name,
              for (final id in playthrough.playerIds) playersById[id]?.name ?? '',
            ].join(' '),
            _searchController.text,
          );
    }).sorted((play, other) => other.startDate.compareTo(play.startDate));
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(AppText.bgStatsTitle, style: AppTheme.titleTextStyle)),
        body: SafeArea(
          child: PageContainer(
            child: Observer(
              builder: (_) {
                final plays = _findPlays();
                return ListView(
                  children: [
                    if (_isBusy) const LinearProgressIndicator(),
                    _targets(),
                    _choice(plays),
                    _buttons(plays),
                    StatisticsCard(
                      title: AppText.bgStatsLimitsTitle,
                      children: [
                        Text(
                          AppText.bgStatsLimits,
                          style: AppTheme.theme.textTheme.titleMedium,
                        ),
                      ],
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      );

  Widget _targets() => StatisticsCard(
        title: AppText.bgStatsWhich,
        children: [
          for (final (index, target) in _Target.values.indexed)
            InkWell(
              onTap: () => setState(() => _target = target),
              child: PlayerStatisticsRow(
                leading: AppIcon(
                  target == _target ? AppIcons.picked : AppIcons.notPicked,
                  color: AppColors.accentColor,
                ),
                title: target.title,
                subtitle: target.hint,
                hasSeparator: index < _Target.values.length - 1,
              ),
            ),
        ],
      );

  Widget _choice(List<Playthrough> plays) {
    final everyPlay = widget.playthroughsStore.finishedPlaythroughs;
    final gamesById = widget.boardGamesStore.allBoardGamesMap;
    final playedGames = everyPlay
        .map((play) => gamesById[play.boardGameId])
        .nonNulls
        .toSet()
        .sortedBy((game) => normalizeName(game.name));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        BgcSearchField(
          controller: _searchController,
          hintText: AppText.communityStatsSearchScores,
          onChanged: (_) => setState(() {}),
        ),
        PlayStatsFilterBar(
          filter: _filter,
          playedGames: playedGames,
          firstYear: everyPlay.map((play) => play.startDate.year).minOrNull,
          onChanged: (filter) => setState(() => _filter = filter),
          additionalFilters: [
            if (widget.extrasStore.myPlayerId != null)
              InkWell(
                onTap: () => setState(() => _isOnlyMine = !_isOnlyMine),
                child: StatsFilterChip(
                  label: AppText.bgStatsOnlyMine,
                  isActive: _isOnlyMine,
                  icon: _isOnlyMine ? AppIcons.checked : AppIcons.unchecked,
                ),
              ),
          ],
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: Dimensions.doubleStandardSpacing),
          child: Text(
            plays.isEmpty
                ? AppText.playStatsNoResults
                : sprintf(AppText.bgStatsCountFormat, [
                    formatPlays(plays.length),
                    plays.map((play) => play.boardGameId).toSet().length,
                    plays.expand((play) => play.playerIds).toSet().length,
                  ]),
            style: AppTheme.theme.textTheme.titleMedium,
          ),
        ),
      ],
    );
  }

  Widget _buttons(List<Playthrough> plays) {
    final canExport = plays.isNotEmpty && !_isBusy;
    return Padding(
      padding: const EdgeInsets.all(Dimensions.doubleStandardSpacing),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: Dimensions.standardSpacing,
        children: [
          if (plays.length > _numberOfTestPlays) ...[
            Text(AppText.bgStatsTestHint, style: AppTheme.theme.textTheme.titleMedium),
            ElevatedIconButton(
              title: sprintf(AppText.bgStatsTestFormat, [_numberOfTestPlays]),
              icon: const AppIcon(AppIcons.share, color: AppColors.accentColor),
              color: AppColors.primaryColorExtraLight,
              onPressed: canExport
                  ? () => _run(() => _share(plays.take(_numberOfTestPlays), 'test'))
                  : null,
            ),
          ],
          ElevatedIconButton(
            title: AppText.bgStatsShare,
            icon: const AppIcon(AppIcons.share, color: AppColors.onAccentColor),
            onPressed: canExport ? () => _run(() => _share(plays)) : null,
          ),
          ElevatedIconButton(
            title: AppText.bgStatsSave,
            icon: const AppIcon(AppIcons.save, color: AppColors.onAccentColor),
            onPressed: canExport ? () => _run(() => _save(plays)) : null,
          ),
        ],
      ),
    );
  }

  Future<void> _run(Future<void> Function() action) async {
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _isBusy = true);
    try {
      await action();
    } catch (e, stack) {
      Fimber.e('Export for Board Game Stats', ex: e, stacktrace: stack);
      messenger.showSnackBar(
        SnackBar(content: Text(sprintf(AppText.reviewShareFailedFormat, ['$e']))),
      );
    } finally {
      if (mounted) {
        setState(() => _isBusy = false);
      }
    }
  }

  List<int> _contentOf(Iterable<Playthrough> plays) => utf8.encode(jsonEncode(
        BgStatsExporter(
          playersById: widget.playersStore.playersById,
          boardGamesById: widget.boardGamesStore.allBoardGamesMap,
          scores: widget.scoresStore.scores,
          everyPlaythrough: widget.playthroughsStore.finishedPlaythroughs,
          firstPlayerIds: widget.extrasStore.firstPlayerIds,
          expansionIds: widget.extrasStore.expansionIds,
          myPlayerId: widget.extrasStore.myPlayerId,
        ).export(plays, DateTime.now()),
      ));

  String _nameOf([String? suffix]) => [
        'TN-Dice-BGStats',
        DateFormat('yyyy-MM-dd', 'en').format(DateTime.now()),
        if (suffix != null) suffix,
      ].join('-');

  Future<void> _share(Iterable<Playthrough> plays, [String? suffix]) async {
    final file = File(
      await widget.fileService.createCacheFilePath('${_nameOf(suffix)}.${_target.extension}'),
    );
    await file.writeAsBytes(_contentOf(plays), flush: true);
    await SharePlus.instance.share(ShareParams(
      files: [
        XFile(
          file.path,
          mimeType: _target == _Target.empty ? 'application/json' : 'application/octet-stream',
        ),
      ],
    ));
  }

  Future<void> _save(Iterable<Playthrough> plays) async {
    await FilePicker.platform.saveFile(
      fileName: '${_nameOf()}.${_target.extension}',
      bytes: Uint8List.fromList(_contentOf(plays)),
    );
  }
}
