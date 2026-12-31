import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:collection/collection.dart';
import 'package:file_picker/file_picker.dart';
import 'package:fimber/fimber.dart';
import 'package:flutter/material.dart';
import 'package:flutter_mobx/flutter_mobx.dart';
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
import '../../utilities/bg_stats_matching.dart';
import '../../widgets/common/app_icon.dart';
import '../../widgets/common/app_menu.dart';
import '../../widgets/common/bgc_search_field.dart';
import '../../widgets/common/elevated_icon_button.dart';
import '../../widgets/common/page_container.dart';
import '../../widgets/player_statistics/play_stats_filter_bar.dart';
import '../../widgets/player_statistics/player_statistics_row.dart';
import '../../widgets/player_statistics/statistics_card.dart';
import 'bg_stats_matching_page.dart';

/// Makes a file with the plays of this phone for the app Board Game Stats.
class BgStatsExportPage extends StatefulWidget {
  const BgStatsExportPage({
    required this.playersStore,
    required this.playthroughsStore,
    required this.scoresStore,
    required this.boardGamesStore,
    required this.extrasStore,
    required this.fileService,
    this.matching,
    super.key,
  });

  static const String pageRoute = '/bgStatsExport';

  final PlayersStore playersStore;
  final PlaythroughsStore playthroughsStore;
  final ScoresStore scoresStore;
  final BoardGamesStore boardGamesStore;
  final PlayerExtrasStore extrasStore;
  final FileService fileService;

  /// Already compared, for the tests.
  final BgStatsMatching? matching;

  @override
  State<BgStatsExportPage> createState() => _BgStatsExportPageState();
}

class _BgStatsExportPageState extends State<BgStatsExportPage> {
  /// Enough to see whether everything arrives.
  static const int _numberOfTestPlays = 3;

  /// Who is who in Board Game Stats, for the next time. Text files are left out of the backups.
  static const String _choicesFileName = 'bg_stats_matches.txt';

  final _searchController = TextEditingController();
  bool _isEmpty = false;
  late BgStatsMatching? _matching = widget.matching;
  PlayStatsFilter _filter = const PlayStatsFilter();
  bool _isOnlyMine = false;
  bool _isBusy = false;

  @override
  void dispose() {
    _matching?.dispose();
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
                final found = _findPlays();
                final matching = _isEmpty ? null : _matching;
                final plays = found
                    .where((play) => !(matching?.isLeftOut(play.id) ?? false))
                    .toList();
                return ListView(
                  children: [
                    if (_isBusy) const LinearProgressIndicator(),
                    _targets(),
                    if (!_isEmpty) _backup(),
                    if (_isEmpty || matching != null) ...[
                      _choice(plays, found.length - plays.length),
                      _buttons(plays),
                    ],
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
          for (final isEmpty in [false, true])
            InkWell(
              onTap: () => setState(() => _isEmpty = isEmpty),
              child: PlayerStatisticsRow(
                leading: AppIcon(
                  isEmpty == _isEmpty ? AppIcons.picked : AppIcons.notPicked,
                  color: AppColors.accentColor,
                ),
                title: isEmpty ? AppText.bgStatsEmpty : AppText.bgStatsUsed,
                subtitle: isEmpty ? AppText.bgStatsEmptyHint : AppText.bgStatsUsedHint,
                hasSeparator: !isEmpty,
              ),
            ),
        ],
      );

  Widget _backup() {
    final matching = _matching;
    return StatisticsCard(
      title: AppText.bgStatsBackupTitle,
      children: [
        if (matching == null)
          Text(AppText.bgStatsBackupHint, style: AppTheme.theme.textTheme.titleMedium)
        else
          for (final part in BgStatsPart.values)
            PlayerStatisticsRow(
              title: part.title,
              subtitle: part.describe(matching),
              leading: AppIcon(
                part.needsCheck(matching) ? AppIcons.unchecked : AppIcons.checked,
                color: AppColors.accentColor,
              ),
              value: AppText.bgStatsCheck,
              valueColor: AppColors.accentColor,
              onTap: () => _openMatching(matching, part),
            ),
        const SizedBox(height: Dimensions.standardSpacing),
        ElevatedIconButton(
          title: matching == null ? AppText.bgStatsBackupPick : AppText.bgStatsBackupPickAnother,
          icon: const AppIcon(AppIcons.save, color: AppColors.onAccentColor),
          onPressed: _isBusy ? null : () => _run(_pickBackup),
        ),
      ],
    );
  }

  Future<void> _openMatching(BgStatsMatching matching, BgStatsPart part) async {
    await Navigator.push(
      context,
      MaterialPageRoute<void>(
        settings: const RouteSettings(name: BgStatsMatchingPage.pageRoute),
        builder: (_) => BgStatsMatchingPage(matching: matching, initialPart: part),
      ),
    );
    if (mounted) {
      setState(() {});
      await _run(() => _saveChoices(matching));
    }
  }

  Future<void> _pickBackup() async {
    // Android doesn't know the type of every file, so all of them can be picked
    final result = await FilePicker.platform.pickFiles();
    final path = result?.files.single.path;
    if (path == null) {
      return;
    }

    final messenger = ScaffoldMessenger.of(context);
    final BgStatsBackup backup;
    try {
      backup = BgStatsBackup.parse(utf8.decode(await File(path).readAsBytes()));
    } on FormatException catch (e) {
      Fimber.d('Not a backup of Board Game Stats: $e');
      messenger.showSnackBar(SnackBar(content: Text(AppText.bgStatsBackupWrong)));
      return;
    }

    final choices = await _loadChoices();
    if (mounted) {
      setState(() {
        _matching?.dispose();
        _matching = BgStatsMatching(
          backup: backup,
          playersById: widget.playersStore.playersById,
          boardGamesById: widget.boardGamesStore.allBoardGamesMap,
          playthroughs: widget.playthroughsStore.finishedPlaythroughs,
          scores: widget.scoresStore.scores,
          myPlayerId: widget.extrasStore.myPlayerId,
          pickedPlayers: choices['players'] ?? const {},
          pickedGames: choices['games'] ?? const {},
        );
      });
    }
  }

  Future<File> _choicesFile() async =>
      File(await widget.fileService.createDocumentsFilePath(_choicesFileName));

  Future<Map<String, Map<String, String?>>> _loadChoices() async {
    final file = await _choicesFile();
    if (!file.existsSync()) {
      return const {};
    }

    final json = jsonDecode(await file.readAsString()) as Map<String, dynamic>;
    return json.map(
      (key, value) => MapEntry(key, (value as Map<String, dynamic>).cast<String, String?>()),
    );
  }

  Future<void> _saveChoices(BgStatsMatching matching) async =>
      (await _choicesFile()).writeAsString(jsonEncode({
        'players': matching.pickedPlayers,
        'games': matching.pickedGames,
      }));

  Widget _choice(List<Playthrough> plays, int numberOfLeftOut) {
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
            numberOfLeftOut > 0
                ? sprintf(AppText.bgStatsLeftOutFormat, [
                    formatPlays(plays.length),
                    numberOfLeftOut,
                  ])
            : plays.isEmpty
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
              icon: const AppIcon(AppIcons.share, color: AppColors.onAccentColor),
              onPressed: canExport
                  ? () => _export(
                        plays.take(_numberOfTestPlays),
                        (plays) => _share(plays, 'test'),
                      )
                  : null,
            ),
          ],
          ElevatedIconButton(
            title: AppText.bgStatsShare,
            icon: const AppIcon(AppIcons.share, color: AppColors.onAccentColor),
            onPressed: canExport ? () => _export(plays, _share) : null,
          ),
          ElevatedIconButton(
            title: AppText.bgStatsSave,
            icon: const AppIcon(AppIcons.save, color: AppColors.onAccentColor),
            onPressed: canExport ? () => _export(plays, _save) : null,
          ),
        ],
      ),
    );
  }

  /// Players that are created by mistake are a lot of work in Board Game Stats.
  Future<void> _export(
    Iterable<Playthrough> plays,
    Future<void> Function(Iterable<Playthrough> plays) action,
  ) async {
    final matching = _isEmpty ? null : _matching;
    if (matching != null) {
      final playerIds = plays.expand((play) => play.playerIds).toSet();
      String namesOf(Iterable<String> ids) =>
          ids.map((id) => widget.playersStore.playersById[id]?.name ?? '?').sorted().join(', ');
      final created = playerIds.where((id) => !matching.players.containsKey(id));
      final guessed = playerIds.where(matching.guessedPlayers.contains);
      if (created.isNotEmpty || guessed.isNotEmpty) {
        final isConfirmed = await showDialog<bool>(
          context: context,
          builder: (context) => AppDialog(
            title: AppText.bgStatsPlayersTitle,
            buttons: [
              ElevatedIconButton(
                title: AppText.bgStatsPlayersOk,
                icon: const AppIcon(AppIcons.checked, color: AppColors.onAccentColor),
                onPressed: () => Navigator.pop(context, true),
              ),
              ElevatedIconButton(
                title: AppText.bgStatsPlayersCheck,
                icon: const AppIcon(AppIcons.search, color: AppColors.onAccentColor),
                onPressed: () => Navigator.pop(context, false),
              ),
            ],
            children: [
              if (created.isNotEmpty)
                Text(
                  sprintf(AppText.bgStatsPlayersNewFormat, [namesOf(created)]),
                  style: AppTheme.theme.textTheme.bodyLarge,
                ),
              if (created.isNotEmpty && guessed.isNotEmpty)
                const SizedBox(height: Dimensions.standardSpacing),
              if (guessed.isNotEmpty)
                Text(
                  sprintf(AppText.bgStatsPlayersGuessedFormat, [
                    guessed
                        .map((id) =>
                            '${widget.playersStore.playersById[id]?.name ?? '?'} = ${matching.players[id]!.name}')
                        .sorted()
                        .join(', '),
                  ]),
                  style: AppTheme.theme.textTheme.bodyLarge,
                ),
            ],
          ),
        );
        if (!mounted || isConfirmed == null) {
          return;
        }

        if (!isConfirmed) {
          return _openMatching(matching, BgStatsPart.players);
        }
      }
    }
    await _run(() => action(plays));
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
          knownPlayers: _isEmpty ? const {} : _matching?.players ?? const {},
          knownGames: _isEmpty ? const {} : _matching?.games ?? const {},
        ).export(plays, DateTime.now()),
      ));

  String _nameOf([String? suffix]) => [
        'TN-Dice-BGStats',
        DateTime.now().toString().substring(0, 10),
        if (suffix != null) suffix,
      ].join('-');

  Future<void> _share(Iterable<Playthrough> plays, [String? suffix]) async {
    final file = File(
      await widget.fileService.createCacheFilePath('${_nameOf(suffix)}.json'),
    );
    await file.writeAsBytes(_contentOf(plays), flush: true);
    await SharePlus.instance.share(ShareParams(
      files: [
        XFile(file.path, mimeType: 'application/json'),
      ],
    ));
  }

  Future<void> _save(Iterable<Playthrough> plays) async {
    await FilePicker.platform.saveFile(
      fileName: '${_nameOf()}.json',
      bytes: Uint8List.fromList(_contentOf(plays)),
    );
  }
}
