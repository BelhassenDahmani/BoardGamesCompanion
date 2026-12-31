import 'package:flutter/material.dart';
import 'package:flutter_mobx/flutter_mobx.dart';
import 'package:sprintf/sprintf.dart';

import '../../common/app_colors.dart';
import '../../common/app_icons.dart';
import '../../common/app_text.dart';
import '../../injectable.dart';
import '../../pages/notifications/notifications_page.dart';
import '../../stores/notification_center.dart';
import 'app_icon.dart';

/// Opens the notifications, and counts the new ones.
class NotificationBell extends StatelessWidget {
  const NotificationBell({this.center, super.key});

  final NotificationCenter? center;

  @override
  Widget build(BuildContext context) {
    final center = this.center ??
        (getIt.isRegistered<NotificationCenter>() ? getIt<NotificationCenter>() : null);
    if (center == null) {
      return const SizedBox.shrink();
    }

    return Observer(
      builder: (context) {
        final unread = center.numberOfUnread;
        return IconButton(
          tooltip: unread == 0
              ? AppText.noticesTitle
              : sprintf(AppText.noticesOpenFormat, [unread]),
          icon: Badge(
            isLabelVisible: unread > 0,
            label: Text(unread > 99 ? '99+' : '$unread'),
            backgroundColor: AppColors.redColor,
            textColor: Colors.white,
            child: const AppIcon(AppIcons.notifications, color: AppColors.accentColor),
          ),
          onPressed: () => Navigator.push(
            context,
            MaterialPageRoute<void>(
              settings: const RouteSettings(name: NotificationsPage.pageRoute),
              builder: (_) => NotificationsPage(center: center),
            ),
          ),
        );
      },
    );
  }
}
