import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_mobx/flutter_mobx.dart';
import 'package:share_plus/share_plus.dart';
import 'package:sprintf/sprintf.dart';

import '../../common/app_colors.dart';
import '../../common/app_icons.dart';
import '../../common/app_text.dart';
import '../../common/app_theme.dart';
import '../../models/community/community_models.dart';
import '../../models/home_community.dart';
import '../../stores/community_media_store.dart';
import '../../stores/community_plays_store.dart';
import '../../stores/community_store.dart';
import '../../widgets/common/app_icon.dart';
import '../../widgets/common/page_container.dart';
import '../../widgets/player_statistics/player_statistics_row.dart';
import '../../widgets/player_statistics/statistics_card.dart';
import 'community_owner_actions.dart';
import 'community_statistics_card.dart';
import 'community_widgets.dart';

/// What the user shares with a community, and what its owner can change about it.
class CommunitySettingsPage extends StatefulWidget {
  const CommunitySettingsPage({
    required this.store,
    required this.playsStore,
    required this.mediaStore,
    required this.communityId,
    super.key,
  });

  static const String pageRoute = '/communitySettings';

  final CommunityStore store;
  final CommunityPlaysStore playsStore;
  final CommunityMediaStore mediaStore;
  final String communityId;

  @override
  State<CommunitySettingsPage> createState() => _CommunitySettingsPageState();
}

class _CommunitySettingsPageState extends State<CommunitySettingsPage>
    with CommunityActions, CommunityOwnerActions {
  @override
  CommunityStore get store => widget.store;

  String get _id => widget.communityId;

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          title: const Text(AppText.communitySettings, style: AppTheme.titleTextStyle),
        ),
        body: SafeArea(
          child: PageContainer(
            child: Observer(
              builder: (_) {
                final community = store.community(_id);
                if (community == null) {
                  return const Center(child: Text(AppText.communityClosed));
                }

                final isMine = community.ownerId == store.me?.id;
                final code = store.details(_id)?.code;
                return ListView(
                  children: [
                    if (isBusy) const LinearProgressIndicator(),
                    if (isMine) const PhotosNotice(),
                    _community(community, isMine: isMine),
                    CommunitySharingCard(
                      store: store,
                      playsStore: widget.playsStore,
                      communityId: _id,
                    ),
                    if (code != null) _code(community, code),
                    StatisticsCard(
                      title: isMine ? AppText.communityDelete : AppText.communityLeave,
                      children: [_goodbye(isMine: isMine)],
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      );

  Widget _community(Community community, {required bool isMine}) => StatisticsCard(
        title: community.name,
        children: [
          ValueListenableBuilder<String?>(
            valueListenable: homeCommunityId,
            builder: (_, homeId, __) => SwitchListTile(
              contentPadding: EdgeInsets.zero,
              activeThumbColor: AppColors.accentColor,
              title: Text(
                AppText.homeCommunityOption,
                style: AppTheme.theme.textTheme.bodyLarge,
              ),
              value: homeId == _id,
              onChanged: (isHome) => homeCommunityId.value = isHome ? _id : null,
            ),
          ),
          if (isMine) ...[
            PlayerStatisticsRow(
              leading: const AppIcon(AppIcons.edit),
              title: AppText.communityRename,
              onTap: isBusy ? null : () => rename(community),
            ),
            PlayerStatisticsRow(
              leading: const AppIcon(AppIcons.photo),
              title: community.pictureId == null
                  ? AppText.communityAddLogo
                  : AppText.communityChangeLogo,
              hasSeparator: community.pictureId != null,
              onTap: isBusy ? null : () => changeLogo(_id),
            ),
            if (community.pictureId != null)
              PlayerStatisticsRow(
                leading: const AppIcon(AppIcons.delete),
                title: AppText.communityRemoveLogo,
                hasSeparator: false,
                onTap: isBusy ? null : () => removeLogo(_id),
              ),
          ],
        ],
      );

  Widget _code(Community community, String code) => StatisticsCard(
        title: AppText.communityCode,
        children: [
          Text(AppText.communityCodeHint, style: AppTheme.theme.textTheme.titleMedium),
          PlayerStatisticsRow(
            title: code,
            leading: const AppIcon(AppIcons.copy),
            onTap: () async {
              final messenger = ScaffoldMessenger.of(context);
              await Clipboard.setData(ClipboardData(text: code));
              messenger.showSnackBar(const SnackBar(content: Text(AppText.communityCopyCode)));
            },
          ),
          PlayerStatisticsRow(
            title: AppText.communitySendCode,
            leading: const AppIcon(AppIcons.share),
            onTap: () => SharePlus.instance.share(
              ShareParams(
                text: sprintf(AppText.communityInvitationFormat, [community.name, code]),
              ),
            ),
          ),
          PlayerStatisticsRow(
            title: AppText.communityRenewCode,
            leading: const AppIcon(AppIcons.refresh),
            hasSeparator: false,
            onTap: isBusy ? null : () => run(() => store.renewCode(_id)),
          ),
        ],
      );

  Widget _goodbye({required bool isMine}) => PlayerStatisticsRow(
        leading: AppIcon(isMine ? AppIcons.delete : AppIcons.remove, color: AppColors.redColor),
        title: isMine ? AppText.communityDelete : AppText.communityLeave,
        subtitle: isMine ? AppText.communityDeleteWarning : AppText.communityLeaveWarning,
        hasSeparator: false,
        onTap: isBusy ? null : () => _leave(isMine: isMine),
      );

  Future<void> _leave({required bool isMine}) async {
    final isConfirmed = await confirm(
      isMine ? AppText.communityDelete : AppText.communityLeave,
      isMine ? AppText.communityDeleteWarning : AppText.communityLeaveWarning,
    );
    if (!isConfirmed || !mounted) {
      return;
    }

    final isGone = await run(() async {
      if (isMine) {
        await widget.mediaStore.deleteFilesOfCommunity(_id);
        await store.deleteCommunity(_id);
      } else {
        await store.removeMember(_id, store.me!.id);
      }
    });
    if (isGone && mounted) {
      Navigator.pop(context);
    }
  }
}
