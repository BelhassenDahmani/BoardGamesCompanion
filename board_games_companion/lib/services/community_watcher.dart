import 'dart:async';

import 'package:fimber/fimber.dart';
import 'package:flutter/widgets.dart';
import 'package:injectable/injectable.dart';
import 'package:intl/intl.dart';
import 'package:mobx/mobx.dart';
import 'package:sprintf/sprintf.dart';

import '../common/app_text.dart';
import '../models/community/shared_play.dart';
import '../pages/community/community_page.dart';
import '../pages/community/game_table_page.dart';
import '../pages/notifications/update_dialog.dart';
import '../stores/community_plays_store.dart';
import '../stores/community_store.dart';
import '../stores/notification_center.dart';
import '../stores/player_photos_store.dart';
import '../utilities/community_news.dart';
import '../widgets/player_statistics/player_statistics_row.dart';
import 'app_updates.dart';
import 'community_background.dart';
import 'community_client.dart';
import 'community_notifications.dart';
import 'community_notifier.dart';

/// Keeps the communities up to date while the app is open, and takes care of the notifications.
@singleton
class CommunityWatcher with WidgetsBindingObserver {
  CommunityWatcher(
    this._store,
    this._playsStore,
    this._photosStore,
    this._notifier,
    this._notifications,
    this._center,
    this._updates,
  );

  static const String _importPrefix = 'import-';
  static const Duration _interval = Duration(minutes: 2);

  /// The plays of this phone have to be read first.
  static const Duration _playsDelay = Duration(seconds: 5);

  final CommunityStore _store;
  final CommunityPlaysStore _playsStore;
  final PlayerPhotosStore _photosStore;
  final CommunityNotifier _notifier;
  final CommunityNotifications _notifications;
  final NotificationCenter _center;
  final AppUpdates _updates;

  /// Lets a notification open a page.
  final GlobalKey<NavigatorState> navigatorKey = GlobalKey();

  Timer? _timer;
  bool _hasOpenWindow = false;

  Future<void> start() async {
    WidgetsBinding.instance.addObserver(this);
    unawaited(_center.load());
    _playsStore.onCorrected.add(_announceCorrection);
    unawaited(_quietly(() => _showWindows()));
    final launch = await _notifications.initialize(onTap: (tableId) => unawaited(_open(tableId)));
    reaction((_) => _store.isSignedIn, (_) => unawaited(_update()), fireImmediately: true);
    if (launch.isStartedByTap) {
      await _open(launch.tableId);
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(_center.load());
      // Whoever is in the middle of something finds it behind the bell
      if (!(navigatorKey.currentState?.canPop() ?? true)) {
        unawaited(_quietly(() => _showWindows()));
      } else {
        unawaited(_updates.check());
      }
      _watch();
    } else if (state == AppLifecycleState.paused) {
      _timer?.cancel();
      // A play might just have been logged
      unawaited(_quietly(() => _playsStore.share()));
    }
  }

  Future<void> _update() => _quietly(() async {
        if (!_store.isSignedIn) {
          _timer?.cancel();
          await cancelCommunityNews();
          return;
        }

        final isAllowed = await _notifications.request();
        await scheduleCommunityNews();
        _watch();
        if (isAllowed) {
          await _notifier.preventDelaysOnce();
        }
      });

  void _watch() {
    _timer?.cancel();
    if (_store.isSignedIn) {
      _timer = Timer.periodic(_interval, (_) => unawaited(_quietly(() => _check())));
      unawaited(_quietly(() async {
        await _check();
        await _playsStore.share();
        await Future<void>.delayed(_playsDelay);
        await _playsStore.loadAllIfOld();
        await _announcePlays();
        await _photosStore.update();
      }));
    }
  }

  /// What is new in this version, and then whether there is a newer one.
  Future<void> _showWindows() async {
    if (_hasOpenWindow) {
      return;
    }

    _hasOpenWindow = true;
    try {
      final versions = await _updates.findUnseenPatchNotes();
      if (versions.isNotEmpty) {
        await _showWindow((context) async {
          await showPatchNotes(context, versions);
          await _updates.markPatchNotesAsSeen();
        });
      }
      final update = await _updates.check();
      if (update != null && await _updates.isDue(update)) {
        await _showWindow((context) => showUpdateDialog(context, _updates, update));
      }
    } finally {
      _hasOpenWindow = false;
    }
  }

  Future<void> _showWindow(Future<void> Function(BuildContext context) show) async {
    final context = navigatorKey.currentContext;
    if (context != null && context.mounted) {
      await show(context);
    }
  }

  Future<void> _announcePlays() async {
    final plays = _playsStore.playsToImport;
    if (plays.isNotEmpty && !_playsStore.isImportHidden) {
      await _center.replace(
        _importPrefix,
        NewsItem(
          key: '$_importPrefix${plays.first.id}',
          channel: NewsChannel.plays,
          title: AppText.noticesPlaysToImport,
          body: sprintf(AppText.noticesPlaysToImportFormat, [formatPlays(plays.length)]),
        ),
      );
    }
  }

  void _announceCorrection(SharedPlay play) => unawaited(_center.add([
        NewsItem(
          key: 'corrected-${play.id}-${DateTime.now().millisecondsSinceEpoch}',
          channel: NewsChannel.plays,
          title: AppText.noticesCorrected,
          body: sprintf(AppText.noticesCorrectedFormat, [
            play.gameName,
            DateFormat('d MMM y').format(play.playedAt),
            _store.user(play.recorderId)?.name ?? '?',
          ]),
        ),
      ]));

  Future<void> _check() async {
    if (await _notifier.check() > 0 && _store.isLoaded) {
      await _store.refresh();
    }
  }

  Future<void> _open(String? tableId) async {
    if (tableId == CommunityNotifications.updatePayload) {
      final update = await _updates.check();
      if (update != null && !_hasOpenWindow) {
        _hasOpenWindow = true;
        await _showWindow((context) => showUpdateDialog(context, _updates, update));
        _hasOpenWindow = false;
      }
      return;
    }

    unawaited(navigatorKey.currentState?.pushNamed(CommunityPage.pageRoute));
    if (tableId == null) {
      return;
    }

    await _quietly(() async {
      await _store.refresh();
      if (_store.table(tableId) != null) {
        unawaited(
          navigatorKey.currentState?.pushNamed(GameTablePage.pageRoute, arguments: tableId),
        );
      }
    });
  }

  /// Nobody has asked for this, so nobody has to know when it fails.
  Future<void> _quietly(Future<void> Function() action) async {
    try {
      await action();
    } on CommunityException catch (e) {
      Fimber.d('Community: $e');
    } catch (e, stack) {
      Fimber.e('Community', ex: e, stacktrace: stack);
    }
  }
}
