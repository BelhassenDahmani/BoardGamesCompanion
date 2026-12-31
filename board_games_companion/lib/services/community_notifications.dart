import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:injectable/injectable.dart';

import '../common/app_colors.dart';
import '../common/app_text.dart';
import '../utilities/community_news.dart';

/// Shows the news of the communities as notifications of Android.
@singleton
class CommunityNotifications {
  static const MethodChannel _settingsChannel =
      MethodChannel('com.belhassen.boardgamescompanion/notifications');

  /// See android/app/src/main/res/raw/keep.xml, it isn't mentioned anywhere else.
  static const String _icon = 'ic_notification';

  final FlutterLocalNotificationsPlugin _plugin = FlutterLocalNotificationsPlugin();

  /// The news about an update open something else than the communities.
  static const String updatePayload = 'update';

  /// [onTap] gets the id of the table or the [updatePayload], or null for all other news.
  ///
  /// Returns whether a notification has started the app, together with its table.
  Future<({bool isStartedByTap, String? tableId})> initialize({
    void Function(String? tableId)? onTap,
  }) async {
    await _plugin.initialize(
      const InitializationSettings(android: AndroidInitializationSettings(_icon)),
      onDidReceiveNotificationResponse: (response) => onTap?.call(_tableIdOf(response)),
    );
    if (onTap == null) {
      return (isStartedByTap: false, tableId: null);
    }

    final details = await _plugin.getNotificationAppLaunchDetails();
    final response = details?.notificationResponse;
    return (
      isStartedByTap: (details?.didNotificationLaunchApp ?? false) && response != null,
      tableId: response == null ? null : _tableIdOf(response),
    );
  }

  String? _tableIdOf(NotificationResponse response) =>
      (response.payload?.isEmpty ?? true) ? null : response.payload;

  Future<bool> areEnabled() async => await _android?.areNotificationsEnabled() ?? false;

  /// Android asks the user, but only the first two times.
  Future<bool> request() async => await _android?.requestNotificationsPermission() ?? false;

  Future<void> openSettings() => _settingsChannel.invokeMethod('openSettings');

  /// Whether Android may hold back the checks for news to save battery, for hours in the worst case.
  Future<bool> areDelayed() async =>
      await _settingsChannel.invokeMethod<bool>('isDelayed') ?? false;

  /// Android asks the user to let the app check for news anytime.
  Future<void> preventDelays() => _settingsChannel.invokeMethod('preventDelays');

  Future<void> show(NewsItem item) => _plugin.show(
        _idOf(item.key),
        item.title,
        item.body,
        NotificationDetails(
          android: AndroidNotificationDetails(
            item.channel.name,
            switch (item.channel) {
              NewsChannel.invitations => AppText.communityInvitations,
              NewsChannel.myTables => AppText.communityMyTables,
              NewsChannel.newTables => AppText.newsNewTables,
              NewsChannel.plays => AppText.noticesPlays,
              NewsChannel.app => AppText.noticesApp,
            },
            importance: item.channel == NewsChannel.newTables
                ? Importance.defaultImportance
                : Importance.high,
            priority: item.channel == NewsChannel.newTables
                ? Priority.defaultPriority
                : Priority.high,
            styleInformation: BigTextStyleInformation(item.body),
            color: Color(AppColors.accentColor.toARGB32()),
            onlyAlertOnce: true,
          ),
        ),
        payload: item.channel == NewsChannel.app ? updatePayload : item.tableId ?? '',
      );

  AndroidFlutterLocalNotificationsPlugin? get _android => _plugin
      .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();

  /// The same in the app and in the background, unlike the hash code of a string.
  int _idOf(String key) {
    var hash = 17;
    for (final unit in key.codeUnits) {
      hash = (hash * 31 + unit) & 0x7FFFFFFF;
    }

    return hash;
  }
}
