import 'package:flutter/material.dart';
import 'package:flutter_mobx/flutter_mobx.dart';
import 'package:sprintf/sprintf.dart';

import '../../common/app_colors.dart';
import '../../common/app_icons.dart';
import '../../common/app_text.dart';
import '../../common/app_theme.dart';
import '../../common/dimensions.dart';
import '../../models/community/community_models.dart';
import '../../models/community/plays_sharing.dart';
import '../../models/hive/player.dart';
import '../../stores/community_plays_store.dart';
import '../../stores/community_store.dart';
import '../../widgets/common/app_icon.dart';
import '../../widgets/player_statistics/player_statistics_row.dart';
import '../../widgets/player_statistics/search_selection_page.dart';
import '../../widgets/player_statistics/statistics_card.dart';
import 'community_setup.dart';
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
          final community = widget.store.community(id);
          final chosen = playsStore.sharingOf(id);
          return StatisticsCard(
            title: AppText.communityShareTitle,
            children: [
              if (isBusy) const LinearProgressIndicator(),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                activeThumbColor: AppColors.accentColor,
                title: Text(
                  AppText.communityShareMyGames,
                  style: AppTheme.theme.textTheme.bodyLarge,
                ),
                value: community?.sharesGames ?? false,
                onChanged: isBusy || community == null
                    ? null
                    : (sharesGames) =>
                        run(() => widget.store.setSharesGames(id, sharesGames: sharesGames)),
              ),
              const SizedBox(height: Dimensions.standardSpacing),
              StatisticsTitle(title: AppText.sharingMyPlays),
              Text(AppText.sharingText, style: AppTheme.theme.textTheme.titleMedium),
              for (final sharing in PlaysSharing.values)
                // Older servers only know the other two
                if (sharing != PlaysSharing.all || (community?.canShareAllPlays ?? false))
                  PlayerStatisticsRow(
                    leading: AppIcon(
                      sharing == chosen ? AppIcons.picked : AppIcons.notPicked,
                      color: sharing == chosen ? AppColors.accentColor : null,
                    ),
                    title: sharing.title,
                    subtitle: sharing.hint,
                    hasSeparator: sharing != PlaysSharing.nothing,
                    onTap: isBusy || chosen == null || sharing == chosen
                        ? null
                        : () => run(() => playsStore.setSharing(id, sharing)),
                  ),
            ],
          );
        },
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
        if (isMe) {
          await askWhoIAm(context, _store, member);
          if (mounted) {
            await run(() => _store.load(widget.communityId));
          }
          return;
        }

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
  const newId = '';
  final player = await Navigator.push<Player>(
    context,
    MaterialPageRoute<Player>(
      settings: const RouteSettings(name: SearchSelectionPage.playersPageRoute),
      builder: (_) => SearchSelectionPage<Player>(
        title: sprintf(AppText.memberWhoIsFormat, [member.name]),
        searchHint: AppText.playerPageSearchHintText,
        items: [
          Player(id: newId, name: sprintf(AppText.memberNewPlayerFormat, [member.name])),
          // Everybody else is somebody already
          ...store.players.where((player) {
            final userId = store.userIdOf(player);
            return userId == null || userId == member.id;
          }),
        ],
        nameOf: (player) => player.name ?? '',
        leadingOf: (player) => PlayerStatisticsAvatar(player: player),
      ),
    ),
  );
  if (player != null && context.mounted) {
    await onPicked(player.id == newId ? await store.createPlayer(member.name) : player);
  }
}
