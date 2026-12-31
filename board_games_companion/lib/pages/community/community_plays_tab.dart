import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_mobx/flutter_mobx.dart';
import 'package:intl/intl.dart';

import '../../common/app_text.dart';
import '../../common/app_theme.dart';
import '../../common/dimensions.dart';
import '../../models/community/shared_play.dart';
import '../../models/play_search.dart';
import '../../models/player_profile_statistics.dart';
import '../../models/play_stats_filter.dart';
import '../../stores/community_plays_store.dart';
import '../../stores/community_store.dart';
import '../../utilities/shared_plays_converter.dart';
import '../../widgets/board_games/games_sliver.dart';
import '../../widgets/player_statistics/play_search_bar.dart';
import '../../widgets/player_statistics/player_statistics_row.dart';
import '../player_statistics/play_details_page.dart';
import '../player_statistics/player_statistics_view_model.dart';
import 'community_widgets.dart';

/// All plays of a community, whether there was a table for them or not.
class CommunityPlaysTab extends StatefulWidget {
  const CommunityPlaysTab({
    required this.store,
    required this.playsStore,
    required this.communityId,
    required this.isBusy,
    required this.onRefresh,
    required this.goBackPageRoute,
    this.header,
    this.initialSearch = const PlaySearch(),
    super.key,
  });

  final CommunityStore store;
  final CommunityPlaysStore playsStore;
  final String communityId;
  final bool isBusy;
  final Future<void> Function() onRefresh;
  final String goBackPageRoute;

  /// Shown first, for plays that are missing.
  final Widget? header;
  final PlaySearch initialSearch;

  @override
  State<CommunityPlaysTab> createState() => _CommunityPlaysTabState();
}

class _CommunityPlaysTabState extends State<CommunityPlaysTab> {
  static DateFormat get _dateFormat => DateFormat('EEE d MMM y');

  late PlaySearch _search = widget.initialSearch;
  CommunityPlays? _calculatedPlays;
  late PlayerStatisticsViewModel _viewModel;

  /// Newest first, seen by the user or by one of those who have played.
  late Map<String, PlayerPlay> _playsById;

  @override
  void initState() {
    super.initState();
    unawaited(widget.playsStore.refreshIfOld(widget.communityId));
  }

  /// There may be thousands of plays, so this is only done when something has changed.
  void _calculate(CommunityPlays plays) {
    if (identical(plays, _calculatedPlays)) {
      return;
    }

    _viewModel = PlayerStatisticsViewModel.shared(ConvertedSharedPlays(plays.plays));
    final myId = widget.store.me?.id;
    _playsById = {};
    for (final player in [
      ..._viewModel.playersWithPlays.where((player) => player.id == myId),
      ..._viewModel.playersWithPlays.where((player) => player.id != myId),
    ]) {
      for (final play in _viewModel.plays(player, const PlayStatsFilter())) {
        _playsById.putIfAbsent(play.playthrough.id, () => play);
      }
    }
    _calculatedPlays = plays;
  }

  @override
  Widget build(BuildContext context) => Observer(
        builder: (context) {
          final plays = widget.playsStore.of(widget.communityId);
          if (plays == null || plays.plays.isEmpty) {
            return CommunityScrollView(
              isBusy: widget.isBusy,
              onRefresh: widget.onRefresh,
              children: [
                if (widget.header != null) widget.header!,
                if (plays != null) _text(AppText.communityStatsNone),
              ],
            );
          }

          _calculate(plays);
          final found = _search.apply(
            _viewModel.withScores(_playsById.values.toList()),
            expansionNamesOf: _viewModel.expansionNames,
            now: DateTime.now(),
          );
          return CommunityScrollView(
            isBusy: widget.isBusy,
            onRefresh: widget.onRefresh,
            sliver: SliverPadding(
              padding: const EdgeInsets.symmetric(horizontal: Dimensions.standardSpacing),
              sliver: SliverList.builder(
                itemCount: found.length,
                itemBuilder: (context, index) =>
                    _play(context, _playsById[found[index].playthrough.id]!),
              ),
            ),
            children: [
              if (widget.header != null) widget.header!,
              if (!plays.isShared) _text(AppText.communityStatsNotShared),
              PlaySearchBar(
                search: _search,
                onChanged: (search) => setState(() => _search = search),
                numberOfResults: found.length,
                numberOfPlays: _playsById.length,
                players: _viewModel.playersWithPlays,
                playedGames: _viewModel.playedGames,
                firstYear: _viewModel.firstYear,
                hasNotesAndExpansions: _viewModel.hasNotesAndExpansions,
              ),
            ],
          );
        },
      );

  Widget _text(String text) => Padding(
        padding: const EdgeInsets.all(Dimensions.standardSpacing),
        child: Text(text, style: AppTheme.theme.textTheme.titleMedium),
      );

  Widget _play(BuildContext context, PlayerPlay play) {
    final game = play.boardGame;
    final name = game?.name ?? AppText.playerPlaysRemovedGame;
    final isCoop = isCoopGame(game);
    final expansions = _viewModel.expansionNames(play.playthrough.id);
    final scores = _viewModel.scoresOf(play);
    final names = [
      for (final score in scores)
        [
          if (!isCoop && score.result?.place != null) '${score.result!.place}.',
          _nameOf(score),
          if (score.points != null) '(${score.points})',
        ].join(' '),
    ];
    return PlayerStatisticsRow(
      leading: GamePhoto(
        id: game?.id ?? '',
        imageUrl: widget.playsStore.photoOf(
          name,
          gameId: game?.id,
          playPhoto: game?.thumbnailUrl,
        ),
      ),
      title: name,
      isCoop: isCoop,
      subtitle: [
        if (expansions.isNotEmpty) '+ ${expansions.join(', ')}',
        _dateFormat.format(play.playthrough.startDate.toLocal()),
        names.join(', '),
      ].join('\n'),
      onTap: game == null
          ? null
          : () => openPlay(
                context,
                _viewModel,
                play,
                goBackPageRoute: widget.goBackPageRoute,
              ),
    );
  }

  String _nameOf(PlayScore score) {
    final player = score.player;
    return player == null
        ? AppText.playDetailsOtherPlayer
        : widget.store.user(player.id)?.name ?? player.name ?? AppText.playDetailsOtherPlayer;
  }
}
