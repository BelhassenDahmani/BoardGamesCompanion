import 'package:flutter/material.dart';
import 'package:flutter_mobx/flutter_mobx.dart';

import '../../common/app_icons.dart';
import '../../common/app_text.dart';
import '../../common/dimensions.dart';
import '../../models/hive/player.dart';
import '../../models/play_stats_filter.dart';
import '../../pages/community/member_statistics_page.dart';
import '../../pages/player_statistics/player_statistics_view_model.dart';
import '../../stores/community_plays_store.dart';
import '../player_statistics/play_stats_filter_bar.dart';
import '../player_statistics/statistics_card.dart';
import 'player_profile_statistics_section.dart';

enum _Scope { withMe, onThisPhone, elsewhere, community }

/// Statistics of a player. Plays with the user of the app and plays with other people, imported
/// from BGG, are never added up.
class PlayerStatisticsTabs extends StatefulWidget {
  const PlayerStatisticsTabs({
    required this.viewModel,
    required this.player,
    this.playsStore,
    super.key,
  });

  final PlayerStatisticsViewModel viewModel;
  final Player player;
  final CommunityPlaysStore? playsStore;

  @override
  State<PlayerStatisticsTabs> createState() => _PlayerStatisticsTabsState();
}

class _PlayerStatisticsTabsState extends State<PlayerStatisticsTabs> {
  _Scope? _selectedScope;

  @override
  Widget build(BuildContext context) => Observer(
        builder: (_) {
          final me = widget.viewModel.me;
          final isMe = me?.id == widget.player.id;
          final scopes = [
            if (me != null && !isMe) _Scope.withMe,
            _Scope.onThisPhone,
            if (!isMe) _Scope.elsewhere,
            if (_userId != null) _Scope.community,
          ];
          final scope = scopes.contains(_selectedScope) ? _selectedScope! : scopes.first;

          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (scopes.length > 1)
                Padding(
                  padding: const EdgeInsets.all(Dimensions.standardSpacing),
                  child: Wrap(
                    spacing: Dimensions.standardSpacing,
                    runSpacing: Dimensions.standardSpacing,
                    children: [
                      for (final availableScope in scopes)
                        InkWell(
                          onTap: () => setState(() => _selectedScope = availableScope),
                          child: StatsFilterChip(
                            label: _label(availableScope),
                            isActive: availableScope == scope,
                            icon: _icon(availableScope),
                          ),
                        ),
                    ],
                  ),
                ),
              _statistics(scope, me),
            ],
          );
        },
      );

  /// The account of the player, if they have one.
  String? get _userId => widget.playsStore?.userIdOf(widget.player);

  Widget _statistics(_Scope scope, Player? me) {
    final viewModel = widget.viewModel;
    final player = widget.player;
    const filter = PlayStatsFilter();

    switch (scope) {
      case _Scope.withMe:
        return PlayerProfileStatisticsSection(
          player: player,
          opponent: me,
          statistics: viewModel.statistics(player, filter, opponent: me),
        );
      case _Scope.onThisPhone:
        return PlayerProfileStatisticsSection(
          player: player,
          statistics: viewModel.statistics(player, filter),
        );
      case _Scope.elsewhere:
        if (!viewModel.hasElsewherePlays(player)) {
          return const StatisticsCard(
            title: AppText.playerStatsElsewhere,
            children: [Text(AppText.playerStatsElsewhereEmpty)],
          );
        }

        return PlayerProfileStatisticsSection(
          player: player,
          isElsewhere: true,
          statistics: viewModel.elsewhere(player).statistics(player, filter),
        );
      case _Scope.community:
        return MemberStatistics(playsStore: widget.playsStore!, userId: _userId!);
    }
  }

  String _label(_Scope scope) => switch (scope) {
        _Scope.withMe => AppText.playerStatsWithMe,
        _Scope.onThisPhone => AppText.playerStatsOnThisPhone,
        _Scope.elsewhere => AppText.playerStatsElsewhere,
        _Scope.community => AppText.playerStatsCommunity,
      };

  IconData _icon(_Scope scope) => switch (scope) {
        _Scope.withMe => AppIcons.players,
        _Scope.onThisPhone => AppIcons.phone,
        _Scope.elsewhere => AppIcons.online,
        _Scope.community => AppIcons.community,
      };
}
