import 'dart:convert';
import 'dart:io';

import 'package:board_games_companion/common/app_text.dart';
import 'package:board_games_companion/pages/notifications/notifications_page.dart';
import 'package:board_games_companion/pages/notifications/update_dialog.dart';
import 'package:board_games_companion/services/app_updates.dart';
import 'package:board_games_companion/stores/notification_center.dart';
import 'package:board_games_companion/utilities/community_news.dart';
import 'package:board_games_companion/widgets/common/notification_bell.dart';
import 'package:crypto/crypto.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart';
import 'package:http/testing.dart';
import 'package:package_info_plus/package_info_plus.dart';

import '../mocks/temporary_file_service.dart';

void main() {
  const releases = 'https://github.com/BelhassenDahmani/BoardGamesCompanion/releases';
  final apk = List.generate(5000, (index) => index % 251);

  late TemporaryFileService fileService;
  late NotificationCenter center;
  late AppUpdates updates;
  late Map<String, dynamic> answer;
  late List<int> sentApk;

  void installed(String version, {int build = 100, bool isUpdated = true}) =>
      PackageInfo.setMockInitialValues(
        appName: 'TN Dice Companion',
        packageName: 'x',
        version: version,
        buildNumber: '$build',
        buildSignature: '',
        installTime: DateTime(2026, 12),
        updateTime: DateTime(2026, 12, isUpdated ? 31 : 1),
      );

  setUp(() {
    TestWidgetsFlutterBinding.ensureInitialized();
    fileService = TemporaryFileService();
    center = NotificationCenter(fileService);
    sentApk = apk;
    answer = {
      'version': '1.7',
      'build': 101,
      'url': '$releases/download/tn-1.7/app.apk',
      'size': apk.length,
      'sha256': sha256.convert(apk).toString(),
      'patchNotes': {
        'version': '1.7',
        'english': [
          {'title': 'Something new', 'text': 'More about it.'},
        ],
        'french': <dynamic>[],
      },
    };
    updates = AppUpdates(fileService, center)
      ..client = MockClient((request) async => request.url.path.endsWith('.json')
          ? Response(jsonEncode(answer), 200)
          : Response.bytes(sentApk, 200));
    installed('1.6');
  });

  test('GIVEN a newer build WHEN checking THEN it is offered and announced once', () async {
    expect((await updates.check())!.version, '1.7');
    await updates.check();
    expect(center.notices.single.item.channel, NewsChannel.app);
    expect(await updates.findNews(), isNull);

    final update = updates.available!;
    expect(await updates.isDue(update), isTrue);
    await updates.postpone(update);
    expect(await updates.isDue(update), isFalse);
  });

  test('GIVEN the same build or another address WHEN checking THEN nothing is offered', () async {
    answer['build'] = 100;
    expect(await updates.check(), isNull);

    answer
      ..['build'] = 101
      ..['url'] = 'https://example.com/app.apk';
    updates = AppUpdates(fileService, center)..client = updates.client;
    expect(await updates.check(), isNull);
    expect(center.notices, isEmpty);
  });

  test('GIVEN no release yet WHEN checking THEN it stays silent', () async {
    updates.client = MockClient((_) async => Response('Not Found', 404));
    expect(await updates.check(), isNull);
    updates.client = MockClient((_) async => throw const SocketException('offline'));
    expect(await updates.check(), isNull);
  });

  test('GIVEN an update WHEN downloading THEN only the right file is accepted', () async {
    final update = (await updates.check())!;
    var progress = 0.0;
    final path = await updates.download(update, onProgress: (value) => progress = value);
    expect(File(path).readAsBytesSync(), apk);
    expect(progress, 1);

    // It isn't downloaded twice
    sentApk = [1, 2, 3];
    expect(await updates.download(update), path);
    File(path).deleteSync();
    await expectLater(updates.download(update), throwsFormatException);
    expect(File(path).existsSync(), isFalse);
  });

  test('GIVEN an update of the app WHEN opening it THEN the patch notes show up once', () async {
    expect((await updates.findUnseenPatchNotes()).map((notes) => notes.version), contains('1.6'));
    // They come back until somebody has seen them
    expect(await updates.findUnseenPatchNotes(), isNotEmpty);
    await updates.markPatchNotesAsSeen();
    expect(await updates.findUnseenPatchNotes(), isEmpty);
  });

  test('GIVEN a version that was seen WHEN updating THEN only the later ones show up', () async {
    await updates.markPatchNotesAsSeen();
    installed('1.7', build: 101);
    expect((await updates.findUnseenPatchNotes()).map((notes) => notes.version), isNot(contains('1.6')));
  });

  test('GIVEN a first installation WHEN opening it THEN there are no patch notes', () async {
    installed('1.6', isUpdated: false);
    expect(await updates.findUnseenPatchNotes(), isEmpty);
  });

  test('GIVEN the patch notes WHEN reading them THEN both languages say the same', () async {
    for (final version in await updates.loadPatchNotes()) {
      final lengths = version.notes.values.map((notes) => notes.length).toSet();
      expect(lengths, hasLength(1));
      expect(lengths.single, greaterThan(0));
    }
  });

  test('GIVEN news WHEN adding them again THEN they count once and stay after a restart', () async {
    const item = NewsItem(key: 'a', channel: NewsChannel.myTables, title: 'Seat', body: 'Brass');
    await Future.wait([center.add([item]), center.add([item])]);
    expect(center.numberOfUnread, 1);
    await center.markAllAsRead();

    final restarted = NotificationCenter(fileService);
    await restarted.load();
    expect(restarted.notices.single.isRead, isTrue);
    const import = NewsItem(key: 'import-1', channel: NewsChannel.plays, title: '', body: '');
    const other = NewsItem(key: 'import-2', channel: NewsChannel.plays, title: '', body: '');
    await restarted.replace('import-', import);
    await restarted.replace('import-', other);
    expect(restarted.notices.map((notice) => notice.item.key), ['import-2', 'a']);
  });

  testWidgets('GIVEN unread news WHEN opening the bell THEN they are listed and read',
      (tester) async {
    Future<void> settle() async {
      for (var i = 0; i < 40; i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
        await tester.pump(const Duration(milliseconds: 100));
      }
    }

    await tester.runAsync(() => center.add(const [
          NewsItem(key: 'a', channel: NewsChannel.myTables, title: 'A seat', body: 'Brass'),
          NewsItem(key: 'b', channel: NewsChannel.plays, title: 'Corrected', body: 'Azul'),
        ]));
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(appBar: AppBar(actions: [NotificationBell(center: center)])),
    ));
    expect(find.text('2'), findsOneWidget);
    await tester.tap(find.byType(NotificationBell));
    await settle();
    expect(find.byType(NotificationsPage), findsOneWidget);
    expect(center.numberOfUnread, 0);
    await tester.enterText(find.byType(TextField), 'azul');
    await settle();
    expect(find.text('A seat'), findsNothing);
    expect(find.text('Corrected'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('GIVEN an update WHEN agreeing THEN Android gets the file', (tester) async {
    final calls = <MethodCall>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('tndice/updates'),
      (call) async {
        calls.add(call);
        return null;
      },
    );
    final update = (await tester.runAsync(() => updates.check()))!;
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(body: UpdateDialog(updates: updates, update: update)),
    ));
    expect(find.text('Something new'), findsOneWidget);
    await tester.tap(find.text('Update to 1.7'));
    for (var i = 0; i < 20 && calls.isEmpty; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
      await tester.pump(const Duration(milliseconds: 100));
    }
    await tester.pump(const Duration(milliseconds: 100));
    expect(calls.single.method, 'install');
    expect(calls.single.arguments, endsWith('.apk'));
    expect(find.text(AppText.updateReady), findsOneWidget);

    // Android refuses, so the next try goes another way
    await tester.binding.defaultBinaryMessenger.handlePlatformMessage(
      'tndice/updates',
      const StandardMethodCodec().encodeMethodCall(const MethodCall('failed', false)),
      (_) {},
    );
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text(AppText.updateNotInstalled), findsOneWidget);
    calls.clear();
    await tester.tap(find.text(AppText.updateRetry));
    for (var i = 0; i < 20 && calls.isEmpty; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(calls.single.method, 'open');
  });
}
