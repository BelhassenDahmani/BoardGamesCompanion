import 'package:flutter/material.dart';
import 'package:flutter_mobx/flutter_mobx.dart';
import 'package:sprintf/sprintf.dart';

import '../../common/app_colors.dart';
import '../../common/app_icons.dart';
import '../../common/app_text.dart';
import '../../common/app_theme.dart';
import '../../models/community/community_models.dart';
import '../../models/hive/player.dart';
import '../../stores/community_plays_store.dart';
import '../../stores/community_store.dart';
import '../../utilities/shared_plays_converter.dart';
import '../../widgets/common/app_icon.dart';
import '../../widgets/player_statistics/player_statistics_row.dart';
import '../../widgets/player_statistics/search_selection_page.dart';
import '../../widgets/player_statistics/statistics_card.dart';
import '../player_statistics/player_statistics_view_model.dart';
import '../player_statistics/players_ranking_page.dart';
import 'community_widgets.dart';

/// Shares the plays with the other members: who is who on this phone, and the ranking.
class CommunityStatisticsCard extends StatefulWidget {
  const CommunityStatisticsCard({
    required this.store,
    required this.playsStore,
    required this.communityId,
    required this.members,
    required this.myId,
    super.key,
  });

  final CommunityStore store;
  final CommunityPlaysStore playsStore;
  final String communityId;
  final List<CommunityUser> members;
  final String? myId;

  @override
  State<CommunityStatisticsCard> createState() => _CommunityStatisticsCardState();
}

class _CommunityStatisticsCardState extends State<CommunityStatisticsCard>
    with CommunityActions {
  CommunityPlaysStore get _store => widget.playsStore;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        run(() => _store.load(widget.communityId));
      }
    });
  }

  @override
  Widget build(BuildContext context) => Observer(
        builder: (context) {
          final plays = _store.of(widget.communityId);
          final community = widget.store.community(widget.communityId);
          final unknownMembers =
              widget.members.where((member) => _store.playerOf(member) == null).toList();
          return StatisticsCard(
            title: AppText.memberStats,
            children: [
              if (isBusy) const LinearProgressIndicator(),
              Text(
                '${AppText.memberStatsIntro}\n\n${AppText.championHint}',
                style: AppTheme.theme.textTheme.titleMedium,
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                activeThumbColor: AppColors.accentColor,
                title: Text(
                  AppText.memberStatsShare,
                  style: AppTheme.theme.textTheme.bodyLarge,
                ),
                value: plays?.isShared ?? false,
                onChanged: isBusy || plays == null
                    ? null
                    : (isShared) =>
                        run(() => _store.setShared(widget.communityId, isShared: isShared)),
              ),
              if (community?.canShareAllPlays ?? false)
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  activeThumbColor: AppColors.accentColor,
                  title: Text(
                    AppText.shareAllSwitch,
                    style: AppTheme.theme.textTheme.bodyLarge,
                  ),
                  subtitle: Text(
                    AppText.shareAllSwitchHint,
                    style: AppTheme.theme.textTheme.titleMedium,
                  ),
                  value: (plays?.isShared ?? false) && (community!.sharesAllPlays ?? false),
                  onChanged: isBusy || !(plays?.isShared ?? false)
                      ? null
                      : (isShared) =>
                          run(() => _store.setAllShared(widget.communityId, isShared: isShared)),
                ),
              for (final member in unknownMembers) _question(member),
              PlayerStatisticsRow(
                leading: const AppIcon(AppIcons.ranking),
                title: AppText.playersRankingPageTitle,
                subtitle: plays == null
                    ? null
                    : sprintf(
                        AppText.memberStatsPlaysFormat,
                        [withoutDuplicates(plays.plays).length],
                      ),
                hasSeparator: false,
                onTap: plays == null || plays.plays.isEmpty
                    ? null
                    : () => Navigator.push<void>(
                          context,
                          MaterialPageRoute<void>(
                            settings: const RouteSettings(name: PlayersRankingPage.pageRoute),
                            builder: (_) => PlayersRankingPage(
                              viewModel: PlayerStatisticsViewModel.shared(
                                ConvertedSharedPlays(plays.plays),
                              ),
                            ),
                          ),
                        ),
              ),
            ],
          );
        },
      );

  Widget _question(CommunityUser member) {
    final suggestion = _store.suggestedPlayerOf(member);
    final isMe = member.id == widget.myId;
    return PlayerStatisticsRow(
      leading: CommunityUserAvatar(user: member),
      title: isMe
          ? AppText.memberWhoAmI
          : sprintf(AppText.memberWhoIsFormat, [member.name]),
      subtitle: suggestion == null
          ? AppText.memberPickPlayer
          : sprintf(AppText.memberIsItFormat, [suggestion.name ?? '']),
      onTap: () async {
        if (suggestion != null) {
          final isRight = await confirm(
            member.name,
            sprintf(AppText.memberConfirmFormat, [suggestion.name ?? '', member.name]),
          );
          if (isRight && mounted) {
            await _link(member, suggestion);
          }
          if (isRight || !mounted) {
            return;
          }
        }
        if (!mounted) {
          return;
        }
        await pickPlayerOf(context, _store, member, (player) => _link(member, player));
      },
    );
  }

  Future<void> _link(CommunityUser member, Player player) =>
      run(() async {
        await _store.link(member, player);
        await _store.load(widget.communityId);
      });
}

/// Asks which player of this phone is [member].
Future<void> pickPlayerOf(
  BuildContext context,
  CommunityPlaysStore store,
  CommunityUser member,
  Future<void> Function(Player player) onPicked,
) async {
  final player = await Navigator.push<Player>(
    context,
    MaterialPageRoute<Player>(
      settings: const RouteSettings(name: SearchSelectionPage.playersPageRoute),
      builder: (_) => SearchSelectionPage<Player>(
        title: sprintf(AppText.memberWhoIsFormat, [member.name]),
        searchHint: AppText.playerPageSearchHintText,
        items: store.players,
        nameOf: (player) => player.name ?? '',
        leadingOf: (player) => PlayerStatisticsAvatar(player: player),
      ),
    ),
  );
  if (player != null && context.mounted) {
    await onPicked(player);
  }
}
