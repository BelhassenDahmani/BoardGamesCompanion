import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../common/app_text.dart';
import '../../common/app_theme.dart';
import '../../common/constants.dart';
import '../../common/dimensions.dart';
import '../../extensions/string_extensions.dart';
import '../../models/hive/board_game_details.dart';
import '../../models/hive/playthrough.dart';
import '../../services/bgg_sync_service.dart';
import '../../services/expansions_service.dart';
import '../../stores/board_games_store.dart';
import '../../stores/player_extras_store.dart';
import '../../stores/players_store.dart';
import '../../stores/playthroughs_store.dart';
import '../../stores/scores_store.dart';
import '../../utilities/bgg_import_planner.dart';
import '../../utilities/launcher_helper.dart';
import '../../widgets/common/bgc_search_field.dart';
import '../../widgets/common/loading_indicator_widget.dart';
import '../../widgets/common/page_container.dart';
import '../../widgets/player_statistics/player_statistics_row.dart';
import '../../widgets/player_statistics/statistics_card.dart';

/// Lists the games and the plays that the user has in the app but not on BGG.
///
/// BGG grants no right to use its private API, the only one that can add anything. That's why the
/// user adds them on the BGG website, and this page only makes it quicker.
class BggExportPage extends StatefulWidget {
  const BggExportPage({
    required this.syncService,
    required this.expansionsService,
    required this.extrasStore,
    required this.playersStore,
    required this.playthroughsStore,
    required this.scoresStore,
    required this.boardGamesStore,
    super.key,
  });

  static const String pageRoute = '/bggExport';

  final BggSyncService syncService;
  final ExpansionsService expansionsService;
  final PlayerExtrasStore extrasStore;
  final PlayersStore playersStore;
  final PlaythroughsStore playthroughsStore;
  final ScoresStore scoresStore;
  final BoardGamesStore boardGamesStore;

  @override
  State<BggExportPage> createState() => _BggExportPageState();
}

class _BggExportPageState extends State<BggExportPage> {
  static final DateFormat _dateFormat = DateFormat('yyyy-MM-dd');

  final _searchController = TextEditingController();
  String? _message;
  List<BoardGameDetails>? _games;
  List<Playthrough>? _plays;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    _compare();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          title: const Text(AppText.bggExportPageTitle, style: AppTheme.titleTextStyle),
        ),
        body: SafeArea(
          child: PageContainer(child: SizedBox.expand(child: _content(context))),
        ),
      );

  Widget _content(BuildContext context) {
    if (_message != null) {
      return Padding(
        padding: const EdgeInsets.all(Dimensions.doubleStandardSpacing),
        child: Text(_message!, style: AppTheme.theme.textTheme.bodyLarge),
      );
    }

    if (_games == null || _plays == null) {
      return const Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          LoadingIndicator(),
          SizedBox(height: Dimensions.doubleStandardSpacing),
          Text(AppText.bggExportComparing),
        ],
      );
    }

    final games = _games!.where((game) => _matches(game.name)).toList();
    final plays = _plays!
        .where((play) => _matches(
              '${widget.boardGamesStore.allBoardGamesMap[play.boardGameId]!.name} '
              '${_describe(play)}',
            ))
        .toList();
    return ListView(
      children: [
        const Padding(
          padding: EdgeInsets.all(Dimensions.standardSpacing),
          child: Text(AppText.bggExportExplanation),
        ),
        BgcSearchField(
          controller: _searchController,
          hintText: AppText.playSearchHint,
          onChanged: (_) => setState(() {}),
        ),
        StatisticsCard(
          title: AppText.bggExportGames,
          count: games.length,
          children: [
            if (games.isEmpty) const Text(AppText.bggExportNothing),
            for (final game in games)
              PlayerStatisticsRow(title: game.name, onTap: () => _openGame(context, game.id)),
          ],
        ),
        StatisticsCard(
          title: AppText.bggExportPlays,
          count: plays.length,
          children: [
            if (plays.isEmpty) const Text(AppText.bggExportNothing),
            for (final play in plays)
              PlayerStatisticsRow(
                title: widget.boardGamesStore.allBoardGamesMap[play.boardGameId]!.name,
                subtitle: _describe(play),
                onTap: () => _openPlay(context, play),
              ),
          ],
        ),
      ],
    );
  }

  bool _matches(String text) => matchesSearchQuery(text, _searchController.text);

  Future<void> _compare() async {
    final me = widget.playersStore.playersById[widget.extrasStore.myPlayerId];
    final username = me?.bggName?.trim() ?? '';
    if (me == null || username.isEmpty) {
      _message = me == null ? AppText.bggImportPickMe : AppText.bggImportNoUsername;
      return;
    }

    try {
      final ownedGameIds = await widget.syncService.fetchOwnedGameIds(username);
      final records = await widget.syncService.fetchPlays(username);
      if (!mounted) {
        return;
      }

      setState(() {
        _games = widget.boardGamesStore.allBoardGames
            .where((game) =>
                (game.isOwned ?? false) && _isOnBgg(game.id) && !ownedGameIds.contains(game.id))
            .toList()
          ..sort((game, otherGame) =>
              game.name.toLowerCase().compareTo(otherGame.name.toLowerCase()));
        _plays = findPlaysMissingOnBgg(
          records: widget.extrasStore.withReplacedGames(
            records,
            widget.boardGamesStore.allBoardGamesMap,
          ),
          me: me,
          expansionIds: widget.extrasStore.expansionIds,
          baseGameIdOf: (id) => widget.expansionsService.baseGameOf(id)?.id,
          playthroughs: widget.playthroughsStore.finishedPlaythroughs.where((play) =>
              _isOnBgg(play.boardGameId) &&
              widget.boardGamesStore.allBoardGamesMap.containsKey(play.boardGameId)),
        );
      });
    } on BggSyncException catch (e) {
      if (mounted) {
        setState(() => _message = e.message);
      }
    }
  }

  /// Games created by the user in the app have an id that isn't a number.
  bool _isOnBgg(String boardGameId) => int.tryParse(boardGameId) != null;

  String _describe(Playthrough play) {
    final minutes = play.endDate?.difference(play.startDate).inMinutes ?? 0;
    final players = widget.scoresStore.scores
        .where((score) => score.playthroughId == play.id)
        .map((score) => [
              widget.playersStore.playersById[score.playerId]?.name ?? '?',
              if (score.scoreFormatted != null) score.scoreFormatted!,
            ].join(' '))
        .join(', ');
    return [
      _dateFormat.format(play.startDate.toLocal()),
      if (minutes > 0) '$minutes min',
      if (players.isNotEmpty) players,
      ...widget.expansionsService.expansionNames(play.id).map((name) => '+ $name'),
    ].join(' - ');
  }

  Future<void> _openPlay(BuildContext context, Playthrough play) async {
    await Clipboard.setData(ClipboardData(text: _describe(play)));
    if (!context.mounted) {
      return;
    }

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        behavior: SnackBarBehavior.floating,
        content: Text(AppText.bggExportCopied),
      ),
    );
    await _openGame(context, play.boardGameId);
  }

  Future<void> _openGame(BuildContext context, String boardGameId) => LauncherHelper.launchUri(
        context,
        '${Constants.boardGameGeekBaseUrl}boardgame/$boardGameId',
        launchMode: LaunchMode.externalApplication,
      );
}
