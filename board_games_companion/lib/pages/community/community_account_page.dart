import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_mobx/flutter_mobx.dart';

import '../../common/app_icons.dart';
import '../../common/app_text.dart';
import '../../common/app_theme.dart';
import '../../services/community_notifications.dart';
import '../../stores/community_media_store.dart';
import '../../stores/community_pictures_store.dart';
import '../../stores/community_plays_store.dart';
import '../../stores/community_store.dart';
import '../../widgets/common/app_icon.dart';
import '../../widgets/common/page_container.dart';
import '../../widgets/player_statistics/player_statistics_row.dart';
import '../../widgets/player_statistics/statistics_card.dart';
import 'community_widgets.dart';
import 'member_statistics_page.dart';

/// The account of the user on the server of the communities.
class CommunityAccountPage extends StatefulWidget {
  const CommunityAccountPage({
    required this.store,
    required this.playsStore,
    required this.mediaStore,
    this.notifications,
    super.key,
  });

  static const String pageRoute = '/communityAccount';

  final CommunityStore store;
  final CommunityPlaysStore playsStore;
  final CommunityMediaStore mediaStore;
  final CommunityNotifications? notifications;

  @override
  State<CommunityAccountPage> createState() => _CommunityAccountPageState();
}

class _CommunityAccountPageState extends State<CommunityAccountPage> with CommunityActions {
  bool? _hasNotifications;
  bool _areNewsDelayed = false;

  /// The answers are given in the settings of Android.
  late final AppLifecycleListener _lifecycleListener;

  CommunityStore get _store => widget.store;

  @override
  void initState() {
    super.initState();
    _lifecycleListener =
        AppLifecycleListener(onResume: () => unawaited(_checkNotifications()));
    unawaited(_checkNotifications());
  }

  @override
  void dispose() {
    _lifecycleListener.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          title: const Text(AppText.communityAccount, style: AppTheme.titleTextStyle),
        ),
        body: SafeArea(
          child: PageContainer(
            child: Observer(
              builder: (context) {
                final me = _store.me;
                return ListView(
                  children: [
                    if (isBusy) const LinearProgressIndicator(),
                    if (me != null)
                      StatisticsCard(
                        title: AppText.communityAccount,
                        children: [
                          PlayerStatisticsRow(
                            leading: CommunityUserAvatar(user: me),
                            title: me.name,
                            subtitle: switch (myPhotoStatus.value) {
                              null || PhotoStatus.none => AppText.photoStatusNone,
                              PhotoStatus.sent => AppText.photoStatusSent,
                              PhotoStatus.unreadable => AppText.photoStatusUnreadable,
                              PhotoStatus.failed => AppText.photoStatusFailed,
                              PhotoStatus.serverOutdated => AppText.photoStatusServer,
                            },
                          ),
                          PlayerStatisticsRow(title: AppText.communityUsername, value: me.username),
                          PlayerStatisticsRow(
                            title: AppText.memberMyStats,
                            onTap: () => Navigator.push<void>(
                              context,
                              MaterialPageRoute<void>(
                                settings: const RouteSettings(name: MemberStatisticsPage.pageRoute),
                                builder: (_) => MemberStatisticsPage(
                                  hasCollection: false,
                                  playsStore: widget.playsStore, user: me),
                              ),
                            ),
                          ),
                          if (_hasNotifications != null)
                            PlayerStatisticsRow(
                              title: AppText.newsTitle,
                              subtitle: AppText.newsHint,
                              value: _hasNotifications! ? AppText.newsOn : AppText.newsOff,
                              onTap: () => _changeNotifications(),
                            ),
                          if (_areNewsDelayed && (_hasNotifications ?? false))
                            PlayerStatisticsRow(
                              leading: const AppIcon(AppIcons.error),
                              title: AppText.newsDelayed,
                              subtitle: AppText.newsDelayedHint,
                              onTap: () => widget.notifications!.preventDelays(),
                            ),
                          PlayerStatisticsRow(
                            title: AppText.communityChangePassword,
                            onTap: () => _changePassword(),
                          ),
                          PlayerStatisticsRow(
                            title: AppText.communitySignOut,
                            onTap: () => _leave(() => _store.signOut()),
                          ),
                          PlayerStatisticsRow(
                            title: AppText.communityDeleteAccount,
                            hasSeparator: false,
                            onTap: () => _deleteAccount(),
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

  /// There is nothing to see here without an account.
  Future<void> _leave(Future<void> Function() action) async {
    if (await run(action) && mounted) {
      Navigator.pop(context);
    }
  }

  Future<void> _checkNotifications() async {
    final isEnabled = await widget.notifications?.areEnabled();
    final areDelayed = await widget.notifications?.areDelayed() ?? false;
    if (mounted) {
      setState(() {
        _hasNotifications = isEnabled;
        _areNewsDelayed = areDelayed;
      });
    }
  }

  /// Android only asks twice, then the user has to go to the settings.
  Future<void> _changeNotifications() async {
    final notifications = widget.notifications!;
    if (_hasNotifications! || !await notifications.request()) {
      await notifications.openSettings();
    }
    await _checkNotifications();
  }

  Future<void> _changePassword() async {
    final password = await askForText(
      AppText.communityChangePassword,
      AppText.communityNewPassword,
      isPassword: true,
    );
    if (password != null && mounted) {
      await run(
        () => _store.changePassword(password),
        successMessage: AppText.communityPasswordChanged,
      );
    }
  }

  Future<void> _deleteAccount() async {
    final isConfirmed = await confirm(
      AppText.communityDeleteAccount,
      AppText.communityDeleteAccountWarning,
    );
    if (isConfirmed && mounted) {
      await _leave(() async {
        await _store.checkCanDeleteAccount();
        for (final community in _store.communities.toList()) {
          if (community.ownerId == _store.me?.id) {
            await widget.mediaStore.deleteFilesOfCommunity(community.id);
          }
        }
        await widget.mediaStore.deleteMyFiles();
        await _store.deleteAccount();
      });
    }
  }
}
