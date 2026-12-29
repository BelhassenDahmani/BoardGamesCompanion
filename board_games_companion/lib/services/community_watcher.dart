import 'dart:async';

import 'package:fimber/fimber.dart';
import 'package:flutter/widgets.dart';
import 'package:injectable/injectable.dart';
import 'package:mobx/mobx.dart';

import '../pages/community/community_page.dart';
import '../pages/community/game_table_page.dart';
import '../stores/community_plays_store.dart';
import '../stores/community_store.dart';
import 'community_background.dart';
import 'community_client.dart';
import 'community_notifications.dart';
import 'community_notifier.dart';

/// Keeps the communities up to date while the app is open, and takes care of the notifications.
@singleton
class CommunityWatcher with WidgetsBindingObserver {
  CommunityWatcher(this._store, this._playsStore, this._notifier, this._notifications);

  static const Duration _interval = Duration(minutes: 2);

  final CommunityStore _store;
  final CommunityPlaysStore _playsStore;
  final CommunityNotifier _notifier;
  final CommunityNotifications _notifications;

  /// Lets a notification open a page.
  final GlobalKey<NavigatorState> navigatorKey = GlobalKey();

  Timer? _timer;

  Future<void> start() async {
    WidgetsBinding.instance.addObserver(this);
    final launch = await _notifications.initialize(onTap: (tableId) => unawaited(_open(tableId)));
    reaction((_) => _store.isSignedIn, (_) => unawaited(_update()), fireImmediately: true);
    if (launch.isStartedByTap) {
      await _open(launch.tableId);
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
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
      }));
    }
  }

  Future<void> _check() async {
    if (await _notifier.check() > 0 && _store.isLoaded) {
      await _store.refresh();
    }
  }

  Future<void> _open(String? tableId) async {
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
