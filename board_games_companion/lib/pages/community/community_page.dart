import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_mobx/flutter_mobx.dart';
import 'package:sprintf/sprintf.dart';

import '../../common/app_colors.dart';
import '../../common/app_icons.dart';
import '../../common/app_text.dart';
import '../../common/app_theme.dart';
import '../../common/dimensions.dart';
import '../../extensions/string_extensions.dart';
import '../../models/community/community_models.dart';
import '../../services/community_notifications.dart';
import '../../stores/community_media_store.dart';
import '../../stores/community_plays_store.dart';
import '../../stores/community_store.dart';
import '../../widgets/common/app_icon.dart';
import '../../widgets/common/bgc_search_field.dart';
import '../../widgets/common/default_icon.dart';
import '../../widgets/common/elevated_icon_button.dart';
import '../../widgets/common/loading_indicator_widget.dart';
import '../../widgets/common/page_container.dart';
import '../../widgets/common/section_tab_bar.dart';
import '../../widgets/player_statistics/player_statistics_row.dart';
import '../../widgets/player_statistics/statistics_card.dart';
import 'community_account_page.dart';
import 'community_details_page.dart';
import 'community_widgets.dart';
import 'create_community_dialog.dart';
import 'game_table_row.dart';
import 'member_statistics_page.dart';
import 'password_reset_page.dart';
import 'share_all_plays.dart';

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
  static const double _avatarSize = 40;
  static const double _pictureSize = 64;
  static const int _minimumFriendsToSearch = 6;

  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _usernameController = TextEditingController();
  bool _isNewAccount = true;
  final _friendsSearchController = TextEditingController();

  CommunityStore get _store => widget.store;

  @override
  void initState() {
    super.initState();
    if (_store.isSignedIn) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _refresh());
    }
  }

  @override
  void dispose() {
    _friendsSearchController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _usernameController.dispose();
    super.dispose();
  }

  Future<void> _refresh() async {
    if (mounted) {
      await run(() => _store.refresh());
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          title: const Text(AppText.communityPageTitle, style: AppTheme.titleTextStyle),
          actions: [
            Observer(
              builder: (_) => _store.me == null
                  ? const SizedBox.shrink()
                  : IconButton(
                      tooltip: AppText.communityAccount,
                      icon: const AppIcon(AppIcons.account),
                      onPressed: () => _openAccount(),
                    ),
            ),
          ],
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
    return DefaultTabController(
      length: 2,
      child: Column(
        children: [
          SectionTabBar(
            titles: [
              AppText.communityTabMine,
              requests.isEmpty
                  ? AppText.communityTabFriends
                  : '${AppText.communityTabFriends} (${requests.length})',
            ],
          ),
          if (isBusy) const LinearProgressIndicator(),
          Expanded(
            child: TabBarView(
              children: [
                KeptTab(child: Observer(builder: (context) => _list(_communities(context, me)))),
                KeptTab(child: Observer(builder: (_) => _list(_friends()))),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _list(List<Widget> children) => RefreshIndicator(
        onRefresh: () => _refresh(),
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          children: children,
        ),
      );

  // ------------------------------------------------------------------ my communities

  List<Widget> _communities(BuildContext context, CommunityUser me) {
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
    return [
      if (_store.communities.isEmpty)
        const Padding(
          padding: EdgeInsets.all(Dimensions.doubleStandardSpacing),
          child: Text(AppText.communityNone, textAlign: TextAlign.center),
        ),
      for (final community in _store.communities)
        _CommunityCard(
          community: community,
          isMine: community.ownerId == me.id,
          onTap: () => Navigator.pushNamed(
            context,
            CommunityDetailsPage.pageRoute,
            arguments: community.id,
          ),
        ),
      Padding(
        padding: const EdgeInsets.all(Dimensions.standardSpacing),
        child: Wrap(
          alignment: WrapAlignment.center,
          spacing: Dimensions.standardSpacing,
          runSpacing: Dimensions.standardSpacing,
          children: [
            ElevatedIconButton(
              title: AppText.communityJoin,
              icon: const DefaultIcon(AppIcons.code),
              onPressed: isBusy ? null : () => _join(),
            ),
            ElevatedIconButton(
              title: AppText.communityCreate,
              icon: const DefaultIcon(AppIcons.add),
              onPressed: isBusy ? null : () => _create(),
            ),
          ],
        ),
      ),
      if (_store.invites.isNotEmpty || invitedTables.isNotEmpty)
        StatisticsCard(
          title: AppText.communityInvitations,
          count: _store.invites.length + invitedTables.length,
          children: [
            for (final invite in _store.invites)
              _Question(
                leading: CommunityPicture(
                  pictureId: invite.pictureId,
                  name: invite.communityName,
                  size: _avatarSize,
                  isRound: false,
                ),
                title: invite.communityName,
                subtitle: sprintf(AppText.communityInvitedByFormat, [invite.invitedBy]),
                onAnswer: ({required isAccepted}) => _answerInvite(
                  invite.communityId,
                  isAccepted: isAccepted,
                ),
              ),
            for (final table in invitedTables)
              GameTableRow(table: table, store: _store, hasCommunityName: true),
          ],
        ),
      if (myTables.isNotEmpty) _tables(AppText.communityMyTables, myTables),
      if (openTables.isNotEmpty) _tables(AppText.communityOpenTables, openTables),
    ];
  }

  Future<void> _create() async {
    final community = await showDialog<NewCommunity>(
      context: context,
      builder: (_) => const CreateCommunityDialog(),
    );
    if (community != null && mounted) {
      await run(() => _store.createCommunity(community.name, logo: community.logo));
    }
  }

  Future<void> _join() async {
    final code = await askForText(
      AppText.communityJoin,
      AppText.communityCode,
      notice: AppText.communitySharingNotice,
    );
    if (code != null && mounted && await run(() => _store.joinWithCode(code))) {
      await _askAboutPlays();
    }
  }

  Future<void> _answerInvite(String communityId, {required bool isAccepted}) async {
    final isDone = await run(() => _store.answerInvite(communityId, isAccepted: isAccepted));
    if (isDone && isAccepted) {
      await _askAboutPlays();
    }
  }

  /// Whoever joins decides right away what the others see.
  Future<void> _askAboutPlays() async {
    for (final community in _store.communities.where(needsPlaysQuestion).toList()) {
      if (!mounted) {
        return;
      }

      final isShared = await askToShareAllPlays(context, community);
      if (isShared != null && mounted) {
        await run(() => widget.playsStore.setAllShared(community.id, isShared: isShared));
      }
    }
  }

  // ------------------------------------------------------------------ my friends

  List<Widget> _friends() {
    final requests = _store.friendships
        .where((friendship) => !friendship.isAccepted && !friendship.isSentByMe)
        .toList();
    final friendships = _store.friendships
        .where((friendship) => friendship.isAccepted || friendship.isSentByMe)
        .toList();
    final hasSearch = friendships.length >= _minimumFriendsToSearch;
    final foundFriendships = [
      for (final friendship in friendships)
        if (!hasSearch ||
            matchesSearchQuery(
              '${friendship.user.name} ${friendship.user.username}',
              _friendsSearchController.text,
            ))
          friendship,
    ];
    return [
      if (requests.isNotEmpty)
        StatisticsCard(
          title: AppText.communityInvitations,
          count: requests.length,
          children: [
            for (final request in requests)
              _Question(
                leading: CommunityUserAvatar(user: request.user, size: _avatarSize),
                title: request.user.name,
                subtitle: '@${request.user.username}\n${AppText.communityFriendRequest}',
                onAnswer: ({required isAccepted}) => run(
                  () => isAccepted
                      ? _store.acceptFriend(request.user.id)
                      : _store.removeFriend(request.user.id),
                ),
              ),
          ],
        ),
      if (hasSearch)
        BgcSearchField(
          controller: _friendsSearchController,
          hintText: AppText.communitySearchFriends,
          onChanged: (_) => setState(() {}),
        ),
      Padding(
        padding: const EdgeInsets.all(Dimensions.standardSpacing),
        child: Text(
          friendships.isEmpty ? AppText.communityNoFriends : AppText.communityFriendsHint,
          style: AppTheme.theme.textTheme.titleMedium,
        ),
      ),
      for (final friendship in foundFriendships)
        _PictureCard(
          picture: CommunityUserAvatar(user: friendship.user, size: _pictureSize),
          title: friendship.user.name,
          subtitle: '@${friendship.user.username}',
          details: friendship.isAccepted ? null : AppText.communityFriendPending,
          onTap: () => friendship.isAccepted
              ? _showFriend(friendship.user)
              : _removeFriend(friendship.user),
        ),
      Padding(
        padding: const EdgeInsets.all(Dimensions.standardSpacing),
        child: Center(
          child: ElevatedIconButton(
            title: AppText.communityAddFriend,
            icon: const DefaultIcon(AppIcons.invite),
            onPressed: isBusy
                ? null
                : () => _ask(
                      AppText.communityAddFriend,
                      AppText.communityUsername,
                      (username) => _store.sendFriendRequest(username),
                    ),
          ),
        ),
      ),
    ];
  }

  void _openAccount() => Navigator.push<void>(
        context,
        MaterialPageRoute<void>(
          settings: const RouteSettings(name: CommunityAccountPage.pageRoute),
          builder: (_) => CommunityAccountPage(
            store: _store,
            playsStore: widget.playsStore,
            mediaStore: widget.mediaStore,
            notifications: widget.notifications,
          ),
        ),
      );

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
    // An index of a community, or one of the options after the last
    final choice = await showDialog<int>(
      context: context,
      builder: (context) => SimpleDialog(
        title: Row(
          spacing: Dimensions.standardSpacing,
          children: [
            CommunityUserAvatar(user: friend, size: _avatarSize),
            Flexible(child: Text(friend.name, style: AppTheme.titleTextStyle)),
          ],
        ),
        children: [
          SimpleDialogOption(
            onPressed: () => Navigator.pop(context, communities.length + 1),
            child: const PlayerStatisticsRow(
              leading: AppIcon(AppIcons.statistics),
              title: AppText.memberStats,
            ),
          ),
          SimpleDialogOption(
            onPressed: () => Navigator.pop(context, communities.length + 2),
            child: const PlayerStatisticsRow(
              leading: AppIcon(AppIcons.games),
              title: AppText.collectionTab,
            ),
          ),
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

    if (choice > communities.length) {
      await Navigator.push<void>(
        context,
        MaterialPageRoute<void>(
          settings: const RouteSettings(name: MemberStatisticsPage.pageRoute),
          builder: (_) => MemberStatisticsPage(
            playsStore: widget.playsStore,
            user: friend,
            opensCollection: choice == communities.length + 2,
          ),
        ),
      );
    } else if (choice == communities.length) {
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

}

class _Question extends StatelessWidget {
  const _Question({
    required this.leading,
    required this.title,
    required this.subtitle,
    required this.onAnswer,
  });

  final Widget leading;
  final String title;
  final String subtitle;
  final void Function({required bool isAccepted}) onAnswer;

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          PlayerStatisticsRow(
            leading: leading,
            title: title,
            subtitle: subtitle,
            hasSeparator: false,
          ),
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

/// A community with its logo and the faces of its members.
class _CommunityCard extends StatelessWidget {
  const _CommunityCard({required this.community, required this.isMine, required this.onTap});

  static const double _logoSize = 80;
  static const double _memberSize = 26;
  static const int _maxNumberOfFaces = 6;

  final Community community;
  final bool isMine;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => _PictureCard(
        picture: CommunityPicture(
          pictureId: community.pictureId,
          name: community.name,
          size: _logoSize,
          isRound: false,
        ),
        title: community.name,
        subtitle: [
          community.members.length == 1
              ? AppText.communityOneMember
              : sprintf(AppText.communityMembersFormat, [community.members.length]),
          if (isMine) AppText.communityOwner,
        ].join(', '),
        onTap: onTap,
        footer: Row(
          spacing: Dimensions.halfStandardSpacing,
          children: [
            for (final member in community.members.take(_maxNumberOfFaces))
              CommunityUserAvatar(user: member, size: _memberSize),
          ],
        ),
      );
}

class _PictureCard extends StatelessWidget {
  const _PictureCard({
    required this.picture,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.details,
    this.footer,
  });

  final Widget picture;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final String? details;
  final Widget? footer;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: Dimensions.standardSpacing,
          vertical: Dimensions.halfStandardSpacing,
        ),
        child: Material(
          color: AppColors.primaryColor,
          shape: RoundedRectangleBorder(
            borderRadius: AppTheme.defaultBorderRadius,
            side: BorderSide(color: AppColors.accentColor.withValues(alpha: 0.25)),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.all(Dimensions.standardSpacing),
              child: Row(
                children: [
                  picture,
                  const SizedBox(width: Dimensions.oneAndHalfStandardSpacing),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      spacing: Dimensions.halfStandardSpacing,
                      children: [
                        Text(title, style: AppTheme.titleTextStyle),
                        Text(subtitle, style: AppTheme.theme.textTheme.bodyMedium),
                        if (details != null)
                          Text(details!, style: AppTheme.theme.textTheme.titleMedium),
                        if (footer != null) footer!,
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
}
