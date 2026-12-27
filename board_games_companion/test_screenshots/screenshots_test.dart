// Renders the main statistics screens into build/screenshots, to review them without a phone.
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:board_games_companion/common/app_theme.dart';
import 'package:board_games_companion/pages/player/player_page.dart';
import 'package:board_games_companion/pages/player/player_view_model.dart';
import 'package:board_games_companion/pages/player_statistics/player_games_page.dart';
import 'package:board_games_companion/pages/player_statistics/player_plays_page.dart';
import 'package:board_games_companion/pages/player_statistics/players_comparison_page.dart';
import 'package:board_games_companion/pages/player_statistics/players_ranking_page.dart';
import 'package:board_games_companion/pages/players/players_page.dart';
import 'package:board_games_companion/pages/players/players_view_model.dart';
import 'package:board_games_companion/widgets/common/page_container.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../test/mocks/player_statistics_test_data.dart';

void main() {
  const alex = PlayerStatisticsTestData.alex;
  final data = PlayerStatisticsTestData();

  setUpAll(() async {
    final manifest =
        jsonDecode(await rootBundle.loadString('FontManifest.json')) as List<dynamic>;
    for (final family in manifest.cast<Map<String, dynamic>>()) {
      final loader = FontLoader(family['family'] as String);
      for (final font in (family['fonts'] as List<dynamic>).cast<Map<String, dynamic>>()) {
        loader.addFont(rootBundle.load(font['asset'] as String));
      }
      await loader.load();
    }
  });

  final pages = <String, (Widget Function(), double)>{
    'players': (
      () => Scaffold(
            body: PageContainer(
              child: PlayersPage(viewModel: PlayersViewModel(data.playersStore)),
            ),
          ),
      700
    ),
    'player': (
      () => PlayerPage(
            viewModel: PlayerViewModel(
              data.playersStore,
              data.playthroughsStore,
              data.scoresStore,
              data.boardGamesStore,
            )..setPlayer(alex),
          ),
      2100
    ),
    'ranking': (() => PlayersRankingPage(viewModel: data.viewModel), 700),
    'comparison': (
      () => PlayersComparisonPage(
            viewModel: data.viewModel,
            initialPlayer: alex,
            initialOpponent: PlayerStatisticsTestData.blake,
          ),
      1250
    ),
    'plays': (() => PlayerPlaysPage(viewModel: data.viewModel, player: alex), 700),
    'games': (() => PlayerGamesPage(viewModel: data.viewModel, player: alex), 500),
  };

  for (final page in pages.entries) {
    testWidgets(page.key, (tester) async {
      tester.view
        ..physicalSize = Size(400, page.value.$2)
        ..devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final key = GlobalKey();
      await tester.pumpWidget(RepaintBoundary(
        key: key,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: AppTheme.theme,
          home: page.value.$1(),
        ),
      ));
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 300)));
      await tester.pumpAndSettle();
      await tester.runAsync(() async {
        final boundary = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
        final image = await boundary.toImage();
        final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
        File('build/screenshots/${page.key}.png')
          ..createSync(recursive: true)
          ..writeAsBytesSync(bytes!.buffer.asUint8List());
      });
    });
  }
}
