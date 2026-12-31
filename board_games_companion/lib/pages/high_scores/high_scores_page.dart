import 'dart:async';

import 'package:collection/collection.dart';
import 'package:flutter/material.dart';
import 'package:flutter_mobx/flutter_mobx.dart';
import 'package:intl/intl.dart';
import 'package:sprintf/sprintf.dart';

import '../../common/app_colors.dart';
import '../../common/app_icons.dart';
import '../../common/app_text.dart';
import '../../common/app_theme.dart';
import '../../common/dimensions.dart';
import '../../extensions/string_extensions.dart';
import '../../models/community/shared_play.dart';
import '../../models/high_scores.dart';
import '../../models/hive/player.dart';
import '../../models/play_stats_filter.dart';
import '../../stores/community_plays_store.dart';
import '../../stores/community_store.dart';
import '../../utilities/shared_plays_converter.dart';
import '../../widgets/board_games/games_sliver.dart';
import '../../widgets/common/app_icon.dart';
import '../../widgets/common/bgc_search_field.dart';
import '../../widgets/common/page_container.dart';
import '../../widgets/player/player_title.dart';
import '../../widgets/player_statistics/play_stats_filter_bar.dart';
import '../../widgets/player_statistics/player_statistics_row.dart';
import '../community/champion_widgets.dart';
import '../community/community_widgets.dart';
import '../player_statistics/player_statistics_view_model.dart';
import 'game_high_scores_page.dart';

/// The record of every game, for everybody or for a single player.
class HighScoresPage extends StatefulWidget {
  const HighScoresPage({
    required this.store,
    required this.playsStore,
    required this.phoneViewModel,
    this.communityId,
    this.isMine = false,
    super.key,
  });

  static const String pageRoute = '/highScores';

  final CommunityStore store;
  final CommunityPlaysStore playsStore;

  /// The plays of this phone.
  final PlayerStatisticsViewModel phoneViewModel;

  /// Shown first. Otherwise the first community, or this phone without any.
  final String? communityId;

  /// Starts with the scores of the user.
  final bool isMine;

  @override
  State<HighScoresPage> createState() => _HighScoresPageState();
}

enum _Sort { name, newest, plays, score, gap }

/// Opens the page from a card.
class HighScoresRow extends StatelessWidget {
  const HighScoresRow({
    required this.store,
    required this.playsStore,
    required this.phoneViewModel,
    this.communityId,
    this.isMine = false,
    super.key,
  });

  final CommunityStore store;
  final CommunityPlaysStore playsStore;
  final PlayerStatisticsViewModel Function() phoneViewModel;
  final String? communityId;
  final bool isMine;

  @override
  Widget build(BuildContext context) => PlayerStatisticsRow(
        leading: const AppIcon(AppIcons.trophy, color: AppColors.accentColor),
        title: AppText.highScoresTitle,
        subtitle: AppText.highScoresHint,
        hasSeparator: false,
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute<void>(
            settings: const RouteSettings(name: HighScoresPage.pageRoute),
            builder: (_) => HighScoresPage(
              store: store,
              playsStore: playsStore,
              phoneViewModel: phoneViewModel(),
              communityId: communityId,
              isMine: isMine,
            ),
          ),
        ),
      );
}

class _HighScoresPageState extends State<HighScoresPage> with CommunityActions {
  static const String _phone = '';
  static const double _badgeSize = 28;
  static DateFormat get _dateFormat => DateFormat('d MMM y');

  final _searchController = TextEditingController();
  late String _source = widget.communityId ?? widget.store.communities.firstOrNull?.id ?? _phone;
  late String? _playerId = widget.isMine ? _myId : null;
  PlayStatsFilter _filter = const PlayStatsFilter();
  _Sort _sort = _Sort.name;
  bool _isOnlyRecords = false;

  CommunityPlays? _convertedPlays;
  PlayerStatisticsViewModel? _sharedViewModel;

  String? get _myId =>
      _source == _phone ? widget.phoneViewModel.me?.id : widget.store.me?.id;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => unawaited(_load()));
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final source = _source;
    if (!mounted || source == _phone) {
      return;
    }

    if (widget.playsStore.of(source) == null) {
      await run(() => widget.playsStore.load(source));
    } else {
      await widget.playsStore.refreshIfOld(source);
    }
  }

  /// Null until the plays have arrived.
  PlayerStatisticsViewModel? get _viewModel {
    if (_source == _phone) {
      return widget.phoneViewModel;
    }

    final plays = widget.playsStore.of(_source);
    if (!identical(plays, _convertedPlays)) {
      _convertedPlays = plays;
      _sharedViewModel = plays == null
          ? null
          : PlayerStatisticsViewModel.shared(ConvertedSharedPlays(plays.plays));
    }
    return _sharedViewModel;
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text(AppText.highScoresTitle, style: AppTheme.titleTextStyle)),
        body: SafeArea(
          child: PageContainer(
            child: Observer(
              builder: (_) {
                final viewModel = _viewModel;
                final everyGame = viewModel?.highScores(_filter) ?? const <GameHighScores>[];
                final games = _findGames(everyGame);
                return CustomScrollView(
                  slivers: [
                    SliverToBoxAdapter(child: _header(viewModel, everyGame)),
                    if (viewModel != null && games.isEmpty)
                      SliverToBoxAdapter(child: _text(AppText.highScoresNone)),
                    GamesSliver(games: [for (final game in games) _entry(viewModel!, game)]),
                  ],
                );
              },
            ),
          ),
        ),
      );

  Widget _text(String text) => Padding(
        padding: const EdgeInsets.all(Dimensions.doubleStandardSpacing),
        child: Text(text, textAlign: TextAlign.center, style: AppTheme.theme.textTheme.titleMedium),
      );

  Widget _header(PlayerStatisticsViewModel? viewModel, List<GameHighScores> games) {
    final playerId = _playerId;
    final held = playerId == null ? 0 : games.where((game) => game.isHeldBy(playerId)).length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (isBusy) const LinearProgressIndicator(),
        BgcSearchField(
          controller: _searchController,
          hintText: AppText.communityStatsSearchScores,
          onChanged: (_) => setState(() {}),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: Dimensions.standardSpacing),
          child: Wrap(
            spacing: Dimensions.standardSpacing,
            runSpacing: Dimensions.standardSpacing,
            children: [
              HighScoresPlayerMenu(
                players: viewModel?.playersWithPlays ?? const [],
                playerId: playerId,
                myId: _myId,
                nameOf: _nameOf,
                onChanged: (playerId) => setState(() {
                  _playerId = playerId;
                  if (playerId == null) {
                    _isOnlyRecords = false;
                    _sort = _sort == _Sort.gap ? _Sort.name : _sort;
                  }
                }),
              ),
              if (widget.store.communities.isNotEmpty)
                StatsFilterMenu<String>(
                  value: _source,
                  label: _sourceLabel(_source),
                  options: {
                    for (final community in widget.store.communities)
                      community.id: community.name,
                    _phone: AppText.highScoresPhone,
                  },
                  onSelected: (source) => _changeSource(source),
                ),
              StatsFilterMenu<_Sort>(
                value: _sort,
                label: _sortLabel(_sort),
                icon: AppIcons.sort,
                options: {
                  for (final sort in _Sort.values)
                    if (sort != _Sort.gap || playerId != null) sort: _sortLabel(sort),
                },
                onSelected: (sort) => setState(() => _sort = sort),
              ),
              if (playerId != null)
                InkWell(
                  onTap: () => setState(() => _isOnlyRecords = !_isOnlyRecords),
                  child: StatsFilterChip(
                    label: AppText.highScoresOnlyRecords,
                    isActive: _isOnlyRecords,
                    icon: _isOnlyRecords ? AppIcons.checked : AppIcons.unchecked,
                  ),
                ),
              const GamesLayoutMenu(),
            ],
          ),
        ),
        PlayStatsFilterBar(
          filter: _filter,
          playedGames: const [],
          firstYear: viewModel?.firstYear,
          hasGameFilter: false,
          hasTypeFilter: false,
          onChanged: (filter) => setState(() => _filter = filter),
        ),
        if (games.isNotEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: Dimensions.standardSpacing),
            child: Text(
              playerId == null
                  ? sprintf(AppText.highScoresGamesFormat, [games.length])
                  : sprintf(AppText.highScoresHeldFormat, [held, games.length]),
              style: AppTheme.theme.textTheme.titleMedium,
            ),
          ),
      ],
    );
  }

  void _changeSource(String source) {
    // The players have other ids there
    final isMe = _playerId != null && _playerId == _myId;
    setState(() {
      _source = source;
      _playerId = isMe ? _myId : null;
      if (_playerId == null) {
        _isOnlyRecords = false;
        _sort = _sort == _Sort.gap ? _Sort.name : _sort;
      }
    });
    unawaited(_load());
  }

  String _sourceLabel(String source) =>
      widget.store.community(source)?.name ?? AppText.highScoresPhone;

  String _sortLabel(_Sort sort) => switch (sort) {
        _Sort.name => AppText.highScoresSortName,
        _Sort.newest => AppText.highScoresSortNewest,
        _Sort.plays => AppText.highScoresSortPlays,
        _Sort.score => AppText.playsSortHighestScore,
        _Sort.gap => AppText.highScoresSortGap,
      };

  String _nameOf(Player player) =>
      (_source == _phone ? null : widget.store.user(player.id)?.name) ?? player.name ?? '';

  /// The one of the chosen player, or the record.
  HighScore? _shownScore(GameHighScores game) =>
      _playerId == null ? game.record : game.bestOf(_playerId!);

  List<GameHighScores> _findGames(List<GameHighScores> games) {
    String nameOf(GameHighScores game) => normalizeName(game.boardGame.name);
    final found = games
        .where((game) =>
            _shownScore(game) != null &&
            (!_isOnlyRecords || game.isHeldBy(_playerId!)) &&
            matchesSearchQuery(
              '${game.boardGame.name} ${_nameOf(game.record.player)}',
              _searchController.text,
            ));
    return found.sorted((game, other) {
      final score = _shownScore(game)!;
      final otherScore = _shownScore(other)!;
      final comparison = switch (_sort) {
        _Sort.name => 0,
        _Sort.newest => otherScore.time.compareTo(score.time),
        _Sort.plays => other.numberOfPlays.compareTo(game.numberOfPlays),
        _Sort.score => otherScore.points.compareTo(score.points),
        _Sort.gap => game.relativeGapOf(score).compareTo(other.relativeGapOf(otherScore)),
      };
      return comparison != 0 ? comparison : nameOf(game).compareTo(nameOf(other));
    });
  }

  GameEntry _entry(PlayerStatisticsViewModel viewModel, GameHighScores game) {
    final score = _shownScore(game)!;
    final isRecord = game.isHeldBy(score.player.id);
    final photo = widget.playsStore.photoOf(
      game.boardGame.name,
      gameId: game.boardGame.id,
      playPhoto: game.boardGame.thumbnailUrl,
    );
    final date = _dateFormat.format(score.time.toLocal());
    return GameEntry(
      id: game.boardGame.id,
      name: game.boardGame.name,
      imageUrl: photo,
      value: score.pointsFormatted,
      details: _playerId == null
          ? '${_nameOf(score.player)}, $date'
          : isRecord
              ? '${AppText.highScoresIsRecord}, $date'
              : sprintf(AppText.highScoresGapFormat, [
                  game.record.pointsFormatted,
                  _nameOf(game.record.player),
                  game.gapOf(score).toStringAsFixed(0),
                ]),
      hasBadgeBox: _playerId != null,
      badge: _playerId == null
          ? PlayerTitleAvatar(player: score.player, size: _badgeSize)
          : isRecord
              ? const CrownIcon()
              : null,
      onTap: () => Navigator.push(
        context,
        MaterialPageRoute<void>(
          settings: const RouteSettings(name: GameHighScoresPage.pageRoute),
          builder: (_) => GameHighScoresPage(
            viewModel: viewModel,
            boardGame: game.boardGame,
            nameOf: _nameOf,
            myId: _myId,
            initialPlayerId: _playerId,
            initialFilter: _filter,
          ),
        ),
      ),
    );
  }
}

/// Everybody, the user or somebody else.
class HighScoresPlayerMenu extends StatelessWidget {
  const HighScoresPlayerMenu({
    required this.players,
    required this.playerId,
    required this.myId,
    required this.nameOf,
    required this.onChanged,
    super.key,
  });

  /// A menu can't choose null.
  static const String _everybody = '';

  final List<Player> players;
  final String? playerId;
  final String? myId;
  final String Function(Player player) nameOf;
  final ValueChanged<String?> onChanged;

  @override
  Widget build(BuildContext context) {
    final options = {
      _everybody: AppText.highScoresEverybody,
      if (myId != null) myId!: AppText.statisticsMe,
      for (final player in players.sortedBy((player) => normalizeName(nameOf(player))))
        if (player.id != myId) player.id: nameOf(player),
    };
    final value = playerId ?? _everybody;
    return StatsFilterMenu<String>(
      value: value,
      label: options[value] ?? AppText.highScoresEverybody,
      isActive: playerId != null,
      options: options,
      onSelected: (option) => onChanged(option == _everybody ? null : option),
    );
  }
}
