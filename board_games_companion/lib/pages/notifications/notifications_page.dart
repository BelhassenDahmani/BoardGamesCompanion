import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_mobx/flutter_mobx.dart';
import 'package:intl/intl.dart';

import '../../common/app_colors.dart';
import '../../common/app_icons.dart';
import '../../common/app_styles.dart';
import '../../common/app_text.dart';
import '../../common/app_theme.dart';
import '../../common/dimensions.dart';
import '../../extensions/string_extensions.dart';
import '../../injectable.dart';
import '../../services/app_updates.dart';
import '../../stores/community_store.dart';
import '../../stores/notification_center.dart';
import '../../utilities/community_news.dart';
import '../../widgets/common/app_icon.dart';
import '../../widgets/common/bgc_search_field.dart';
import '../../widgets/common/page_container.dart';
import '../../widgets/player_statistics/play_stats_filter_bar.dart';
import '../community/community_page.dart';
import '../community/community_widgets.dart';
import '../community/game_table_page.dart';
import 'update_dialog.dart';

/// Everything that has happened, until the user deletes it.
class NotificationsPage extends StatefulWidget {
  const NotificationsPage({required this.center, super.key});

  static const String pageRoute = '/notifications';

  final NotificationCenter center;

  @override
  State<NotificationsPage> createState() => _NotificationsPageState();
}

class _NotificationsPageState extends State<NotificationsPage> with CommunityActions {
  /// A menu can't choose null.
  static const int _everyChannel = -1;

  static DateFormat get _dateFormat => DateFormat('EEE d MMM, HH:mm');

  final _searchController = TextEditingController();

  /// They still look new while the page is open.
  late final Set<String> _unreadKeys = {
    for (final notice in widget.center.notices)
      if (!notice.isRead) notice.item.key,
  };
  bool _isOnlyUnread = false;
  bool _isOldestFirst = false;
  NewsChannel? _channel;

  @override
  void initState() {
    super.initState();
    _unreadKeys;
    // The bell must not change while this page is being built
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => unawaited(widget.center.markAllAsRead()),
    );
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  bool _isUnread(Notice notice) => !notice.isRead || _unreadKeys.contains(notice.item.key);

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          title: const Text(AppText.noticesTitle, style: AppTheme.titleTextStyle),
          actions: [
            Observer(
              builder: (_) => widget.center.notices.isEmpty
                  ? const SizedBox.shrink()
                  : IconButton(
                      tooltip: AppText.noticesClear,
                      icon: const AppIcon(AppIcons.delete, color: AppColors.accentColor),
                      onPressed: () => _clear(),
                    ),
            ),
          ],
        ),
        body: SafeArea(
          child: PageContainer(
            child: Observer(
              builder: (_) {
                final everyNotice = widget.center.notices.toList();
                if (everyNotice.isEmpty) {
                  return _message(AppText.noticesEmpty);
                }

                final notices = everyNotice
                    .where((notice) =>
                        (!_isOnlyUnread || _isUnread(notice)) &&
                        (_channel == null || notice.item.channel == _channel) &&
                        matchesSearchQuery(
                          '${notice.item.title} ${notice.item.body}',
                          _searchController.text,
                        ))
                    .toList();
                return ListView(
                  children: [
                    _filters(everyNotice),
                    if (notices.isEmpty) _message(AppText.noticesNoResults),
                    for (final notice in _isOldestFirst ? notices.reversed : notices)
                      _notice(notice),
                  ],
                );
              },
            ),
          ),
        ),
      );

  Widget _message(String text) => Padding(
        padding: const EdgeInsets.all(Dimensions.doubleStandardSpacing),
        child: Center(
          child: Text(
            text,
            textAlign: TextAlign.center,
            style: AppTheme.theme.textTheme.titleMedium,
          ),
        ),
      );

  Widget _filters(List<Notice> notices) {
    final channels = notices.map((notice) => notice.item.channel).toSet();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        BgcSearchField(
          controller: _searchController,
          hintText: AppText.noticesSearch,
          onChanged: (_) => setState(() {}),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(
            Dimensions.standardSpacing,
            0,
            Dimensions.standardSpacing,
            Dimensions.standardSpacing,
          ),
          child: Wrap(
            spacing: Dimensions.standardSpacing,
            runSpacing: Dimensions.standardSpacing,
            children: [
              InkWell(
                onTap: () => setState(() => _isOnlyUnread = !_isOnlyUnread),
                child: StatsFilterChip(
                  label: AppText.noticesUnread,
                  isActive: _isOnlyUnread,
                  icon: _isOnlyUnread ? AppIcons.checked : AppIcons.unchecked,
                ),
              ),
              StatsFilterMenu<int>(
                value: _channel?.index ?? _everyChannel,
                label: _labelOf(_channel),
                isActive: _channel != null,
                options: {
                  _everyChannel: _labelOf(null),
                  for (final channel in NewsChannel.values)
                    if (channels.contains(channel)) channel.index: _labelOf(channel),
                },
                onSelected: (index) => setState(
                  () => _channel = index == _everyChannel ? null : NewsChannel.values[index],
                ),
              ),
              StatsFilterMenu<bool>(
                value: _isOldestFirst,
                label: _sortLabel(_isOldestFirst),
                options: {for (final isOldest in [false, true]) isOldest: _sortLabel(isOldest)},
                onSelected: (isOldest) => setState(() => _isOldestFirst = isOldest),
              ),
            ],
          ),
        ),
      ],
    );
  }

  String _sortLabel(bool isOldestFirst) =>
      isOldestFirst ? AppText.noticesOldest : AppText.noticesNewest;

  String _labelOf(NewsChannel? channel) => switch (channel) {
        null => AppText.noticesAll,
        NewsChannel.invitations => AppText.communityInvitations,
        NewsChannel.myTables => AppText.communityMyTables,
        NewsChannel.newTables => AppText.newsNewTables,
        NewsChannel.plays => AppText.noticesPlays,
        NewsChannel.app => AppText.noticesApp,
      };

  Widget _notice(Notice notice) {
    final isUnread = _isUnread(notice);
    return Dismissible(
      key: ValueKey(notice.item.key),
      onDismissed: (_) => unawaited(widget.center.remove(notice.item.key)),
      child: Container(
        margin: const EdgeInsets.fromLTRB(
          Dimensions.standardSpacing,
          0,
          Dimensions.standardSpacing,
          Dimensions.standardSpacing,
        ),
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: AppColors.primaryColor,
          borderRadius: BorderRadius.circular(AppStyles.panelContainerCornerRadius),
          border: Border.all(
            color: isUnread ? AppColors.accentColorDark : AppColors.lineColor,
          ),
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: () => _open(notice.item),
            child: Padding(
              padding: const EdgeInsets.all(Dimensions.oneAndHalfStandardSpacing),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: Dimensions.oneAndHalfStandardSpacing,
                children: [
                  AppIcon(
                    switch (notice.item.channel) {
                      NewsChannel.invitations => AppIcons.invite,
                      NewsChannel.myTables => AppIcons.table,
                      NewsChannel.newTables => AppIcons.table,
                      NewsChannel.plays => AppIcons.plays,
                      NewsChannel.app => AppIcons.update,
                    },
                    color: isUnread ? AppColors.accentColor : AppColors.secondaryTextColor,
                  ),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          notice.item.title,
                          style: AppTheme.theme.textTheme.bodyLarge?.copyWith(
                            fontWeight: isUnread ? FontWeight.bold : null,
                          ),
                        ),
                        Text(notice.item.body, style: AppTheme.theme.textTheme.titleMedium),
                        const SizedBox(height: Dimensions.halfStandardSpacing),
                        Text(
                          _dateFormat.format(notice.time),
                          style: AppTheme.sectionHeaderTextStyle,
                        ),
                      ],
                    ),
                  ),
                  if (isUnread)
                    const Badge(backgroundColor: AppColors.redColor, smallSize: 10),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _open(NewsItem item) async {
    if (item.channel == NewsChannel.app) {
      final updates = getIt<AppUpdates>();
      final update = await updates.check();
      if (update != null && mounted) {
        await showUpdateDialog(context, updates, update);
      }
      return;
    }

    final tableId = item.tableId;
    if (tableId != null) {
      final store = getIt<CommunityStore>();
      if (store.table(tableId) == null) {
        await run(() => store.refresh());
      }
      if (store.table(tableId) != null && mounted) {
        await Navigator.pushNamed(context, GameTablePage.pageRoute, arguments: tableId);
        return;
      }
    }

    if (mounted) {
      await Navigator.pushNamed(context, CommunityPage.pageRoute);
    }
  }

  Future<void> _clear() async {
    if (await confirm(AppText.noticesClear, AppText.noticesClearText)) {
      await widget.center.clear();
    }
  }
}
