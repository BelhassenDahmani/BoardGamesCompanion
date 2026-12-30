import 'package:flutter/material.dart';
import 'package:sprintf/sprintf.dart';

import '../../common/app_icons.dart';
import '../../common/app_text.dart';
import '../../common/app_theme.dart';
import '../../common/dimensions.dart';
import '../../models/hive/player.dart';
import '../../services/bgg_import_service.dart';
import '../../services/bgg_sync_service.dart';
import '../../services/expansions_service.dart';
import '../../stores/player_extras_store.dart';
import '../../stores/players_store.dart';
import '../../stores/playthroughs_store.dart';
import '../../utilities/bgg_import_planner.dart';
import '../../widgets/common/default_icon.dart';
import '../../widgets/common/elevated_icon_button.dart';
import '../../widgets/common/loading_indicator_widget.dart';
import '../../widgets/common/page_container.dart';
import '../../widgets/player_statistics/player_statistics_row.dart';
import '../../widgets/player_statistics/statistics_card.dart';

/// Reads the plays of a player from BGG, shows what is going to happen and imports them.
class BggImportPage extends StatefulWidget {
  const BggImportPage({
    required this.player,
    required this.syncService,
    required this.importService,
    required this.expansionsService,
    required this.extrasStore,
    required this.playersStore,
    required this.playthroughsStore,
    super.key,
  });

  static const String pageRoute = '/bggImport';

  final Player player;
  final BggSyncService syncService;
  final BggImportService importService;
  final ExpansionsService expansionsService;
  final PlayerExtrasStore extrasStore;
  final PlayersStore playersStore;
  final PlaythroughsStore playthroughsStore;

  @override
  State<BggImportPage> createState() => _BggImportPageState();
}

class _BggImportPageState extends State<BggImportPage> {
  String? _message;
  String? _progress;
  BggImportPlan? _plan;
  List<String>? _results;
  bool _isImporting = false;
  bool _importPossibleDuplicates = false;

  @override
  void initState() {
    super.initState();
    _prepare();
  }

  @override
  Widget build(BuildContext context) => PopScope(
        // Leaving in the middle would import only a part of the plays
        canPop: !_isImporting,
        child: Scaffold(
          appBar: AppBar(
            title: const Text(AppText.bggImportPageTitle, style: AppTheme.titleTextStyle),
          ),
          body: SafeArea(
            child: PageContainer(child: SizedBox.expand(child: _content())),
          ),
        ),
      );

  Widget _content() {
    if (_message != null) {
      return Padding(
        padding: const EdgeInsets.all(Dimensions.doubleStandardSpacing),
        child: Text(_message!, style: AppTheme.theme.textTheme.bodyLarge),
      );
    }

    if (_results != null) {
      return ListView(
        children: [
          StatisticsCard(
            title: AppText.bggImportDone,
            children: [for (final result in _results!) Text(result)],
          ),
        ],
      );
    }

    if (_plan == null || _isImporting) {
      return Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const LoadingIndicator(),
          const SizedBox(height: Dimensions.doubleStandardSpacing),
          Text(
            _isImporting
                ? AppText.bggImportImporting
                : sprintf(AppText.bggImportFetchingFormat, [widget.player.name ?? '']),
          ),
          if (_progress != null) Text(_progress!),
        ],
      );
    }

    return _preview(_plan!);
  }

  Widget _preview(BggImportPlan plan) => ListView(
        children: [
          StatisticsCard(
            title: AppText.bggImportPreviewTitle,
            children: [
              PlayerStatisticsRow(title: AppText.bggImportFound, value: '${plan.total}'),
              PlayerStatisticsRow(
                title: AppText.bggImportNewPlays,
                value: '${plan.newPlays.length}',
              ),
              if (plan.elsewherePlays.isNotEmpty)
                PlayerStatisticsRow(
                  title: AppText.bggImportElsewhere,
                  subtitle: AppText.bggImportElsewhereHint,
                  value: '${plan.elsewherePlays.length}',
                ),
              PlayerStatisticsRow(
                title: AppText.bggImportAlreadyImported,
                value: '${plan.alreadyImported}',
              ),
              PlayerStatisticsRow(
                title: AppText.bggImportDuplicates,
                subtitle: AppText.bggImportDuplicatesHint,
                value: '${plan.duplicates}',
              ),
              if (plan.possibleDuplicates.isNotEmpty)
                Row(
                  children: [
                    Checkbox(
                      value: _importPossibleDuplicates,
                      onChanged: (isChecked) =>
                          setState(() => _importPossibleDuplicates = isChecked ?? false),
                    ),
                    Expanded(
                      child: PlayerStatisticsRow(
                        title: AppText.bggImportPossibleDuplicates,
                        subtitle: AppText.bggImportPossibleDuplicatesHint,
                        value: '${plan.possibleDuplicates.length}',
                      ),
                    ),
                  ],
                ),
            ],
          ),
          Center(
            child: ElevatedIconButton(
              icon: const DefaultIcon(AppIcons.download),
              title: AppText.bggImportButton,
              onPressed: () => _import(plan),
            ),
          ),
          const SizedBox(height: Dimensions.doubleStandardSpacing),
        ],
      );

  Future<void> _prepare() async {
    final me = widget.playersStore.playersById[widget.extrasStore.myPlayerId];
    final username = widget.player.bggName?.trim() ?? '';
    if (me == null || username.isEmpty) {
      _message = me == null ? AppText.bggImportPickMe : AppText.bggImportNoUsername;
      return;
    }

    try {
      final records = await widget.syncService.fetchPlays(
        username,
        onProgress: (fetched, total) => _showProgress(fetched, total),
      );
      if (mounted) {
        setState(() {
          _progress = null;
          _plan = planBggImport(
            records: widget.extrasStore.withReplacedGames(
              records,
              widget.expansionsService.boardGamesById,
            ),
            owner: widget.player,
            me: me,
            playthroughs: widget.playthroughsStore.playthroughs,
            expansionIds: widget.extrasStore.expansionIds,
            baseGameIdOf: (id) => widget.expansionsService.baseGameOf(id)?.id,
          );
        });
      }
    } on BggSyncException catch (e) {
      if (mounted) {
        setState(() => _message = e.message);
      }
    }
  }

  Future<void> _import(BggImportPlan plan) async {
    setState(() => _isImporting = true);
    final plays = [
      ...plan.newPlays,
      if (_importPossibleDuplicates) ...plan.possibleDuplicates,
    ];
    final total = plays.fold(0, (sum, play) => sum + play.quantity);
    final failed = await widget.importService.addPlays(
      widget.player,
      plays,
      onProgress: (added) => _showProgress(added, plays.length),
    );
    if (widget.player.id != widget.extrasStore.myPlayerId) {
      await widget.extrasStore.setElsewherePlays(widget.player.id, plan.elsewherePlays);
    }

    if (mounted) {
      setState(() {
        _isImporting = false;
        _results = [
          sprintf(AppText.bggImportAddedFormat, [total - failed]),
          if (plan.elsewherePlays.isNotEmpty)
            sprintf(AppText.bggImportElsewhereAddedFormat, [plan.elsewherePlays.length]),
          if (failed > 0) sprintf(AppText.bggImportFailedFormat, [failed]),
        ];
      });
    }
  }

  void _showProgress(int done, int total) {
    if (mounted) {
      setState(() => _progress = sprintf(AppText.bggImportProgressFormat, [done, total]));
    }
  }
}
