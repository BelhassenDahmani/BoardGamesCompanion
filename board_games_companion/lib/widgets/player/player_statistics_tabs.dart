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

enum PlayerStatisticsScope { withMe, onThisPhone, elsewhere, community }

/// Statistics of a player. Plays with the user of the app and plays with other people, imported
/// from BGG, are never added up.
class PlayerStatisticsTabs extends StatefulWidget {
  const PlayerStatisticsTabs({
    required this.viewModel,
    required this.player,
    this.playsStore,
    this.part,
    this.scope,
    this.filter = const PlayStatsFilter(),
    super.key,
  });

  final PlayerStatisticsViewModel viewModel;
  final Player player;
  final CommunityPlaysStore? playsStore;

  /// What to show, everything when null.
  final PlayerStatisticsPart? part;

  /// Which plays are picked, shared by the tabs of a page.
  final ValueNotifier<PlayerStatisticsScope?>? scope;
  final PlayStatsFilter filter;

  @override
  State<PlayerStatisticsTabs> createState() => _PlayerStatisticsTabsState();
}

class _PlayerStatisticsTabsState extends State<PlayerStatisticsTabs> {
  final _ownScope = ValueNotifier<PlayerStatisticsScope?>(null);

  ValueNotifier<PlayerStatisticsScope?> get _scope => widget.scope ?? _ownScope;

  @override
  void dispose() {
    _ownScope.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
        valueListenable: _scope,
        builder: (_, selectedScope, __) => Observer(builder: (_) => _content(selectedScope)),
      );

  Widget _content(PlayerStatisticsScope? selectedScope) {
    final me = widget.viewModel.me;
    final isMe = me?.id == widget.player.id;
    final scopes = [
      if (me != null && !isMe) PlayerStatisticsScope.withMe,
      PlayerStatisticsScope.onThisPhone,
      if (!isMe) PlayerStatisticsScope.elsewhere,
      if (_userId != null) PlayerStatisticsScope.community,
    ];
    final scope = scopes.contains(selectedScope) ? selectedScope! : scopes.first;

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
                    onTap: () => _scope.value = availableScope,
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
  }

  /// The account of the player, if they have one.
  String? get _userId => widget.playsStore?.userIdOf(widget.player);

  Widget _statistics(PlayerStatisticsScope scope, Player? me) {
    final viewModel = widget.viewModel;
    final player = widget.player;
    final filter = widget.filter;

    switch (scope) {
      case PlayerStatisticsScope.withMe:
        return PlayerProfileStatisticsSection(
          part: widget.part,
          filter: filter,
          player: player,
          opponent: me,
          statistics: viewModel.statistics(player, filter, opponent: me),
        );
      case PlayerStatisticsScope.onThisPhone:
        return PlayerProfileStatisticsSection(
          part: widget.part,
          filter: filter,
          player: player,
          statistics: viewModel.statistics(player, filter),
        );
      case PlayerStatisticsScope.elsewhere:
        if (!viewModel.hasElsewherePlays(player)) {
          return const StatisticsCard(
            title: AppText.playerStatsElsewhere,
            children: [Text(AppText.playerStatsElsewhereEmpty)],
          );
        }

        return PlayerProfileStatisticsSection(
          part: widget.part,
          filter: filter,
          player: player,
          isElsewhere: true,
          statistics: viewModel.elsewhere(player).statistics(player, filter),
        );
      case PlayerStatisticsScope.community:
        return MemberStatistics(
          playsStore: widget.playsStore!,
          userId: _userId!,
          part: widget.part,
          filter: filter,
        );
    }
  }

  String _label(PlayerStatisticsScope scope) => switch (scope) {
        PlayerStatisticsScope.withMe => AppText.playerStatsWithMe,
        PlayerStatisticsScope.onThisPhone => AppText.playerStatsOnThisPhone,
        PlayerStatisticsScope.elsewhere => AppText.playerStatsElsewhere,
        PlayerStatisticsScope.community => AppText.playerStatsCommunity,
      };

  IconData _icon(PlayerStatisticsScope scope) => switch (scope) {
        PlayerStatisticsScope.withMe => AppIcons.players,
        PlayerStatisticsScope.onThisPhone => AppIcons.phone,
        PlayerStatisticsScope.elsewhere => AppIcons.online,
        PlayerStatisticsScope.community => AppIcons.community,
      };
}
