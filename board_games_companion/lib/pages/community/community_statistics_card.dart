import 'package:flutter/material.dart';
import 'package:flutter_mobx/flutter_mobx.dart';
import 'package:sprintf/sprintf.dart';

import '../../common/app_colors.dart';
import '../../common/app_text.dart';
import '../../common/app_theme.dart';
import '../../models/community/community_models.dart';
import '../../models/hive/player.dart';
import '../../stores/community_plays_store.dart';
import '../../stores/community_store.dart';
import '../../widgets/player_statistics/player_statistics_row.dart';
import '../../widgets/player_statistics/search_selection_page.dart';
import '../../widgets/player_statistics/statistics_card.dart';
import 'community_widgets.dart';

/// What the user lets the other members see.
class CommunitySharingCard extends StatefulWidget {
  const CommunitySharingCard({
    required this.store,
    required this.playsStore,
    required this.communityId,
    super.key,
  });

  final CommunityStore store;
  final CommunityPlaysStore playsStore;
  final String communityId;

  @override
  State<CommunitySharingCard> createState() => _CommunitySharingCardState();
}

class _CommunitySharingCardState extends State<CommunitySharingCard> with CommunityActions {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        run(() => widget.playsStore.load(widget.communityId));
      }
    });
  }

  @override
  Widget build(BuildContext context) => Observer(
        builder: (_) {
          final playsStore = widget.playsStore;
          final id = widget.communityId;
          final plays = playsStore.of(id);
          final community = widget.store.community(id);
          final isShared = plays?.isShared ?? false;
          return StatisticsCard(
            title: AppText.communityShareTitle,
            children: [
              if (isBusy) const LinearProgressIndicator(),
              _switch(
                AppText.communityShareMyGames,
                value: community?.sharesGames ?? false,
                onChanged: community == null
                    ? null
                    : (sharesGames) => widget.store.setSharesGames(id, sharesGames: sharesGames),
              ),
              _switch(
                AppText.memberStatsShare,
                value: isShared,
                onChanged:
                    plays == null ? null : (isShared) => playsStore.setShared(id, isShared: isShared),
              ),
              if (community?.canShareAllPlays ?? false)
                _switch(
                  AppText.shareAllSwitch,
                  hint: AppText.shareAllSwitchHint,
                  value: isShared && (community!.sharesAllPlays ?? false),
                  onChanged: isShared
                      ? (isShared) => playsStore.setAllShared(id, isShared: isShared)
                      : null,
                ),
            ],
          );
        },
      );

  Widget _switch(
    String title, {
    required bool value,
    required Future<void> Function(bool value)? onChanged,
    String? hint,
  }) =>
      SwitchListTile(
        contentPadding: EdgeInsets.zero,
        activeThumbColor: AppColors.accentColor,
        title: Text(title, style: AppTheme.theme.textTheme.bodyLarge),
        subtitle: hint == null ? null : Text(hint, style: AppTheme.theme.textTheme.titleMedium),
        value: value,
        onChanged:
            isBusy || onChanged == null ? null : (value) => run(() => onChanged(value)),
      );
}

/// Asks which players of this phone the members are, as long as somebody is unknown.
class WhoIsWhoCard extends StatefulWidget {
  const WhoIsWhoCard({
    required this.playsStore,
    required this.communityId,
    required this.members,
    required this.myId,
    super.key,
  });

  final CommunityPlaysStore playsStore;
  final String communityId;
  final List<CommunityUser> members;
  final String? myId;

  @override
  State<WhoIsWhoCard> createState() => _WhoIsWhoCardState();
}

class _WhoIsWhoCardState extends State<WhoIsWhoCard> with CommunityActions {
  CommunityPlaysStore get _store => widget.playsStore;

  @override
  Widget build(BuildContext context) => Observer(
        builder: (_) {
          final unknownMembers =
              widget.members.where((member) => _store.playerOf(member) == null).toList();
          return unknownMembers.isEmpty
              ? const SizedBox.shrink()
              : StatisticsCard(
                  title: AppText.memberWhoIsWho,
                  children: [
                    if (isBusy) const LinearProgressIndicator(),
                    Text(AppText.memberStatsIntro, style: AppTheme.theme.textTheme.titleMedium),
                    for (final member in unknownMembers) _question(member),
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
