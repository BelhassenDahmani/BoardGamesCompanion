import 'dart:ui';

import 'package:flutter/widgets.dart';
import 'package:workmanager/workmanager.dart';

import '../stores/notification_center.dart';
import 'app_updates.dart';
import 'community_client.dart';
import 'community_notifications.dart';
import 'community_notifier.dart';
import 'file_service.dart';
import 'language_service.dart';

const String _taskName = 'community-news';

/// The shortest time that Android allows.
const Duration _frequency = Duration(minutes: 15);

/// Checks for news while the app is closed.
Future<void> scheduleCommunityNews() async {
  await Workmanager().initialize(checkCommunityNews);
  await Workmanager().registerPeriodicTask(
    _taskName,
    _taskName,
    frequency: _frequency,
    constraints: Constraints(networkType: NetworkType.connected),
    existingWorkPolicy: ExistingPeriodicWorkPolicy.update,
  );
}

Future<void> cancelCommunityNews() async {
  await Workmanager().initialize(checkCommunityNews);
  await Workmanager().cancelByUniqueName(_taskName);
}

/// Android starts this on its own, there is no app around it.
@pragma('vm:entry-point')
void checkCommunityNews() => Workmanager().executeTask((_, __) async {
      WidgetsFlutterBinding.ensureInitialized();
      DartPluginRegistrant.ensureInitialized();
      try {
        final fileService = FileService();
        await loadLanguage(fileService);
        final client = CommunityClient(fileService);
        await client.load();
        final notifications = CommunityNotifications();
        await notifications.initialize();
        final center = NotificationCenter(fileService);
        await CommunityNotifier(client, fileService, notifications, center).check();
        final news = await AppUpdates(fileService, center).findNews();
        if (news != null) {
          await notifications.show(news);
        }
      } catch (e) {
        // The next check comes soon enough
        debugPrint('No community news: $e');
      }
      return true;
    });
