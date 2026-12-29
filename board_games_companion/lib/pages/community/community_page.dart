import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_mobx/flutter_mobx.dart';
import 'package:sprintf/sprintf.dart';

import '../../common/app_icons.dart';
import '../../common/app_text.dart';
import '../../common/app_theme.dart';
import '../../common/dimensions.dart';
import '../../models/community/community_models.dart';
import '../../services/community_notifications.dart';
import '../../stores/community_media_store.dart';
import '../../stores/community_plays_store.dart';
import '../../stores/community_store.dart';
import '../../widgets/common/app_icon.dart';
import '../../widgets/common/default_icon.dart';
import '../../widgets/common/elevated_icon_button.dart';
import '../../widgets/common/loading_indicator_widget.dart';
import '../../widgets/common/page_container.dart';
import '../../widgets/player_statistics/player_statistics_row.dart';
import '../../widgets/player_statistics/statistics_card.dart';
import 'community_details_page.dart';
import 'community_widgets.dart';
import 'game_table_row.dart';
import 'member_statistics_page.dart';
import 'password_reset_page.dart';

/// The account of the user with their friends, communities and next tables.
class CommunityPage extends StatefulWidget {
  const CommunityPage({
    required this.store,
    required this.playsStore,
    required this.mediaStore,
    this.notifications,
    super.key,
  });

  static const String pageRoute = '/community';

  final CommunityStore store;
  final CommunityPlaysStore playsStore;
  final CommunityMediaStore mediaStore;
  final CommunityNotifications? notifications;

  @override
  State<CommunityPage> createState() => _CommunityPageState();
}

class _CommunityPageState extends State<CommunityPage> with CommunityActions {
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _usernameController = TextEditingController();
  bool _isNewAccount = true;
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
    if (_store.isSignedIn) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _refresh());
    }
  }

  @override
  void dispose() {
    _lifecycleListener.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _usernameController.dispose();
    super.dispose();
  }

  Future<void> _refresh() async {
    unawaited(_checkNotifications());
    if (mounted) {
      await run(() => _store.refresh());
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          title: const Text(AppText.communityPageTitle, style: AppTheme.titleTextStyle),
        ),
        body: SafeArea(
          child: PageContainer(
            child: Observer(
              builder: (context) {
                if (!_store.isSignedIn) {
                  return _signIn();
                }
                if (!_store.isLoaded) {
                  return isBusy
                      ? const LoadingIndicator()
                      : Center(
                          child: ElevatedIconButton(
                            title: AppText.communityRetry,
                            icon: const DefaultIcon(AppIcons.refresh),
                            onPressed: () => _refresh(),
                          ),
                        );
                }

                return _store.me == null ? _pickUsername() : _home(context, _store.me!);
              },
            ),
          ),
        ),
      );

  Widget _signIn() => ListView(
        children: [
          StatisticsCard(
            title: _isNewAccount ? AppText.communitySignUp : AppText.communitySignIn,
            children: [
              const Text(AppText.communityIntro),
              AutofillGroup(
                child: Column(
                  children: [
                    CommunityTextField(
                      controller: _emailController,
                      label: AppText.communityEmail,
                      keyboardType: TextInputType.emailAddress,
                    ),
                    CommunityTextField(
                      controller: _passwordController,
                      label: AppText.communityPassword,
                      isPassword: true,
                    ),
                  ],
                ),
              ),
              if (_isNewAccount)
                Text(
                  AppText.communityPasswordWarning,
                  style: AppTheme.theme.textTheme.titleMedium,
                ),
              const SizedBox(height: Dimensions.standardSpacing),
              Center(
                child: ElevatedIconButton(
                  title: _isNewAccount ? AppText.communitySignUp : AppText.communitySignIn,
                  icon: const DefaultIcon(AppIcons.signIn),
                  onPressed: isBusy ? null : () => _submit(),
                ),
              ),
              if (!_isNewAccount)
                CommunityTextButton(
                  title: AppText.communityForgotPassword,
                  onPressed: () => Navigator.push<void>(
                    context,
                    MaterialPageRoute<void>(
                      settings: const RouteSettings(name: PasswordResetPage.pageRoute),
                      builder: (_) =>
                          PasswordResetPage(store: _store, email: _emailController.text),
                    ),
                  ),
                ),
              CommunityTextButton(
                title: _isNewAccount ? AppText.communityHaveAccount : AppText.communityNoAccount,
                onPressed: () => setState(() => _isNewAccount = !_isNewAccount),
              ),
            ],
          ),
        ],
      );

  Future<void> _submit() async {
    final email = _emailController.text;
    final password = _passwordController.text;
    if (_isNewAccount && password.length < PasswordResetPage.minimumPasswordLength) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text(AppText.communityPassword)),
      );
      return;
    }

    final isDone = await run(
      () => _isNewAccount ? _store.signUp(email, password) : _store.signIn(email, password),
    );
    if (isDone) {
      _passwordController.clear();
    }
  }

  Widget _pickUsername() => ListView(
        children: [
          StatisticsCard(
            title: AppText.communityUsername,
            children: [
              const Text(AppText.communityUsernameHint),
              CommunityTextField(
                controller: _usernameController,
                label: AppText.communityUsername,
              ),
              Center(
                child: ElevatedIconButton(
                  title: AppText.communitySave,
                  icon: const DefaultIcon(AppIcons.check),
                  onPressed: isBusy
                      ? null
                      : () => run(() => _store.createProfile(_usernameController.text)),
                ),
              ),
              CommunityTextButton(
                title: AppText.communitySignOut,
                onPressed: () => run(() => _store.signOut()),
              ),
            ],
          ),
        ],
      );

  Widget _home(BuildContext context, CommunityUser me) {
    final requests = _store.friendships
        .where((friendship) => !friendship.isAccepted && !friendship.isSentByMe)
        .toList();
    final friendships = _store.friendships
        .where((friendship) => friendship.isAccepted || friendship.isSentByMe)
        .toList();
    final now = DateTime.now();
    final tables = _store.tables.where((table) => !table.isOver(now)).toList();
    final invitedTables = tables
        .where((table) => table.statusOf(me.id) == TablePlayerStatus.invited)
        .toList();
    final myTables = tables.where((table) {
      final status = table.statusOf(me.id);
      return status == TablePlayerStatus.joined || status == TablePlayerStatus.waiting;
    }).toList();
    final openTables = tables
        .where((table) =>
            table.statusOf(me.id) == null &&
            table.visibility == TableVisibility.open &&
            table.freeSeats > 0)
        .toList();

    return RefreshIndicator(
      onRefresh: () => _refresh(),
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          if (isBusy) const LinearProgressIndicator(),
          if (requests.isNotEmpty || _store.invites.isNotEmpty || invitedTables.isNotEmpty)
            StatisticsCard(
              title: AppText.communityInvitations,
              count: requests.length + _store.invites.length + invitedTables.length,
              children: [
                for (final invite in _store.invites)
                  _Question(
                    title: invite.communityName,
                    subtitle: sprintf(AppText.communityInvitedByFormat, [invite.invitedBy]),
                    onAnswer: ({required isAccepted}) => run(
                      () => _store.answerInvite(invite.communityId, isAccepted: isAccepted),
                    ),
                  ),
                for (final request in requests)
                  _Question(
                    title: request.user.name,
                    subtitle: AppText.communityFriendRequest,
                    onAnswer: ({required isAccepted}) => run(
                      () => isAccepted
                          ? _store.acceptFriend(request.user.id)
                          : _store.removeFriend(request.user.id),
                    ),
                  ),
                for (final table in invitedTables)
                  GameTableRow(table: table, store: _store, hasCommunityName: true),
              ],
            ),
          if (myTables.isNotEmpty) _tables(AppText.communityMyTables, myTables),
          if (openTables.isNotEmpty) _tables(AppText.communityOpenTables, openTables),
          StatisticsCard(
            title: AppText.communityMine,
            count: _store.communities.length,
            children: [
              for (final community in _store.communities)
                PlayerStatisticsRow(
                  title: community.name,
                  onTap: () => Navigator.pushNamed(
                    context,
                    CommunityDetailsPage.pageRoute,
                    arguments: community.id,
                  ),
                ),
              PlayerStatisticsRow(
                title: AppText.communityCreate,
                leading: const AppIcon(AppIcons.add),
                onTap: () => _ask(
                  AppText.communityCreate,
                  AppText.communityName,
                  (name) => _store.createCommunity(name),
                  notice: AppText.communitySharingNotice,
                ),
              ),
              PlayerStatisticsRow(
                title: AppText.communityJoin,
                leading: const AppIcon(AppIcons.code),
                hasSeparator: false,
                onTap: () => _ask(
                  AppText.communityJoin,
                  AppText.communityCode,
                  (code) => _store.joinWithCode(code),
                  notice: AppText.communitySharingNotice,
                ),
              ),
            ],
          ),
          StatisticsCard(
            title: AppText.communityFriends,
            count: _store.friends.length,
            children: [
              if (_store.friends.isNotEmpty && _store.communities.isNotEmpty)
                Text(
                  AppText.communityFriendsHint,
                  style: AppTheme.theme.textTheme.titleMedium,
                ),
              for (final friendship in friendships)
                PlayerStatisticsRow(
                  leading: CommunityUserAvatar(user: friendship.user),
                  title: friendship.user.name,
                  subtitle: [
                    if (friendship.user.hasDisplayName) '@${friendship.user.username}',
                    if (!friendship.isAccepted) AppText.communityFriendPending,
                  ].join(', '),
                  onTap: () => friendship.isAccepted
                      ? _showFriend(friendship.user)
                      : _removeFriend(friendship.user),
                ),
              PlayerStatisticsRow(
                title: AppText.communityAddFriend,
                leading: const AppIcon(AppIcons.invite),
                hasSeparator: false,
                onTap: () => _ask(
                  AppText.communityAddFriend,
                  AppText.communityUsername,
                  (username) => _store.sendFriendRequest(username),
                ),
              ),
            ],
          ),
          StatisticsCard(
            title: AppText.communityAccount,
            children: [
              PlayerStatisticsRow(title: AppText.communityUsername, value: me.username),
              PlayerStatisticsRow(
                title: AppText.memberMyStats,
                onTap: () => Navigator.push<void>(
                  context,
                  MaterialPageRoute<void>(
                    settings: const RouteSettings(name: MemberStatisticsPage.pageRoute),
                    builder: (_) => MemberStatisticsPage(playsStore: widget.playsStore, user: me),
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
                onTap: () => run(() => _store.signOut()),
              ),
              PlayerStatisticsRow(
                title: AppText.communityDeleteAccount,
                hasSeparator: false,
                onTap: () => _deleteAccount(),
              ),
            ],
          ),
        ],
      ),
    );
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

  Widget _tables(String title, List<GameTable> tables) => StatisticsCard(
        title: title,
        count: tables.length,
        children: [
          for (final table in tables)
            GameTableRow(table: table, store: _store, hasCommunityName: true),
        ],
      );

  Future<void> _ask(
    String title,
    String label,
    Future<void> Function(String text) action, {
    String? notice,
  }) async {
    final text = await askForText(title, label, notice: notice);
    if (text != null && mounted) {
      await run(() => action(text));
    }
  }

  Future<void> _showFriend(CommunityUser friend) async {
    final communities = _store.communities.toList();
    // An index of a community, or the one after the last to remove the friend
    final choice = await showDialog<int>(
      context: context,
      builder: (context) => SimpleDialog(
        title: Text(friend.name, style: AppTheme.titleTextStyle),
        children: [
          for (final (index, community) in communities.indexed)
            SimpleDialogOption(
              onPressed: () => Navigator.pop(context, index),
              child: PlayerStatisticsRow(
                leading: const AppIcon(AppIcons.inviteFriend),
                title: sprintf(AppText.communityInviteToFormat, [community.name]),
              ),
            ),
          SimpleDialogOption(
            onPressed: () => Navigator.pop(context, communities.length),
            child: const PlayerStatisticsRow(
              leading: AppIcon(AppIcons.remove),
              title: AppText.communityRemoveFriend,
              hasSeparator: false,
            ),
          ),
        ],
      ),
    );
    if (choice == null || !mounted) {
      return;
    }

    if (choice == communities.length) {
      await _removeFriend(friend);
    } else {
      await run(
        () => _store.inviteToCommunity(communities[choice].id, friend.username),
        successMessage: sprintf(AppText.communityInviteSentFormat, [friend.name]),
      );
    }
  }

  Future<void> _removeFriend(CommunityUser user) async {
    final isConfirmed = await confirm(
      AppText.communityFriends,
      sprintf(AppText.communityRemoveFriendFormat, [user.name]),
    );
    if (isConfirmed && mounted) {
      await run(() => _store.removeFriend(user.id));
    }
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
      await run(() async {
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

class _Question extends StatelessWidget {
  const _Question({
    required this.title,
    required this.subtitle,
    required this.onAnswer,
  });

  final String title;
  final String subtitle;
  final void Function({required bool isAccepted}) onAnswer;

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          PlayerStatisticsRow(title: title, subtitle: subtitle, hasSeparator: false),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              CommunityTextButton(
                title: AppText.communityDecline,
                onPressed: () => onAnswer(isAccepted: false),
              ),
              CommunityTextButton(
                title: AppText.communityAccept,
                onPressed: () => onAnswer(isAccepted: true),
              ),
            ],
          ),
        ],
      );
}
