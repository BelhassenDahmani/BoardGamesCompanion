import 'package:board_games_companion/common/enums/game_classification.dart';
import 'package:board_games_companion/common/enums/game_family.dart';
import 'package:board_games_companion/common/enums/playthrough_status.dart';
import 'package:board_games_companion/injectable.dart';
import 'package:board_games_companion/models/hive/player.dart';
import 'package:board_games_companion/models/hive/playthrough.dart';
import 'package:board_games_companion/models/hive/score.dart';
import 'package:board_games_companion/models/player_score.dart';
import 'package:board_games_companion/models/playthroughs/playthrough_details.dart';
import 'package:board_games_companion/pages/edit_playthrough/edit_playthrough_page.dart';
import 'package:board_games_companion/pages/edit_playthrough/edit_playthrough_view_model.dart';
import 'package:board_games_companion/pages/playthroughs/playthroughs_log_game_page.dart';
import 'package:board_games_companion/pages/playthroughs/playthroughs_log_game_view_model.dart';
import 'package:board_games_companion/services/expansions_service.dart';
import 'package:board_games_companion/stores/board_games_store.dart';
import 'package:board_games_companion/stores/player_extras_store.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobx/mobx.dart' show ObservableList;
import 'package:mocktail/mocktail.dart';

import 'analytics_service_mock.dart';
import 'expansions_test_data.dart';
import 'game_playthroughs_details_store_mock.dart';
import 'package:board_games_companion/pages/playthroughs/playthrough_players_selection_page.dart';
import 'package:board_games_companion/pages/playthroughs/playthrough_players_selection_view_model.dart';
import 'players_store_mock.dart';

class _FakeDetails extends Fake implements PlaythroughDetails {}

/// The pages to log and to play a game that has expansions.
class PlayTestData {
  PlayTestData() {
    registerFallbackValue(_FakeDetails());
    data.boardGames['1'] = ExpansionsTestData.settlers.copyWith(
      maxPlayers: 5,
      thumbnailUrl: 'assets/icons/eagle.png',
    );
    when(() => analyticsService.logEvent(
          name: any(named: 'name'),
          parameters: any(named: 'parameters'),
        )).thenAnswer((_) async {});
    when(() => playersStore.players).thenReturn(ObservableList.of(players));
    when(() => playersStore.activePlayers).thenReturn(players);
    when(() => data.playthroughsStore.finishedPlaythroughs).thenReturn(const []);
    when(() => playersStore.loadPlayers()).thenAnswer((_) async {});
    when(() => detailsStore.boardGameId).thenReturn('1');
    when(() => detailsStore.gameClassification).thenReturn(GameClassification.Score);
    when(() => detailsStore.gameGameFamily).thenReturn(GameFamily.HighestScore);
    when(() => detailsStore.updatePlaythrough(any())).thenAnswer((invocation) async {
      saved = invocation.positionalArguments.single as PlaythroughDetails;
    });
    getIt
      ..allowReassignment = true
      ..registerSingleton<BoardGamesStore>(data.boardGamesStore)
      ..registerSingleton<PlayerExtrasStore>(data.extrasStore)
      ..registerSingleton<ExpansionsService>(data.expansionsService)
      ..registerFactory<PlaythroughsLogGameViewModel>(() => logViewModel);
  }

  static const playId = 'play';
  static const players = [
    Player(id: 'awa', name: 'Awakarma'),
    Player(id: 'nyx', name: 'NYX', avatarImageUri: 'assets/icons/eagle.png'),
    Player(id: 'sami', name: 'Sami'),
  ];

  final data = ExpansionsTestData();
  final playersStore = MockPlayersStore();
  final detailsStore = MockGamePlaythroughsDetailsStore();
  final analyticsService = MockAnalyticsService();
  late final logViewModel =
      PlaythroughsLogGameViewModel(playersStore, detailsStore, analyticsService);

  PlaythroughDetails? saved;

  Widget playersPage(List<Player> selectedPlayers) => PlahtyroughPlayersSelectionPage(
        viewModel: PlaythroughPlayersSelectionViewModel(playersStore, data.playthroughsStore),
        selectedPlayers: selectedPlayers,
      );

  Widget logPage({List<Player> players = players}) => Scaffold(
        body: PlaythroughsLogGamePage(
          parentPageTabController: TabController(length: 4, vsync: const TestVSync()),
          initialPlayers: players,
        ),
      );

  /// A play that started [playtime] ago, over when it [hasEnded].
  EditPlaythroughPage playPage(Duration playtime, {bool hasEnded = false}) {
    final start = DateTime.now().subtract(playtime);
    when(() => detailsStore.playthroughsDetails).thenReturn(ObservableList.of([
      PlaythroughDetails(
        playthrough: Playthrough(
          id: playId,
          boardGameId: '1',
          playerIds: players.map((player) => player.id).toList(),
          scoreIds: const [],
          startDate: start,
          endDate: hasEnded ? DateTime.now() : null,
          status: hasEnded ? PlaythroughStatus.Finished : PlaythroughStatus.Started,
        ),
        playerScores: [
          for (final player in players)
            PlayerScore(
              player: player,
              score: Score(id: player.id, playerId: player.id, boardGameId: '1'),
            ),
        ],
      ),
    ]));
    return EditPlaythroughPage(
      viewModel: EditPlaythoughViewModel(detailsStore, data.extrasStore)
        ..setPlaythroughId(playId),
      goBackPageRoute: '/',
      extrasStore: data.extrasStore,
      expansionsService: data.expansionsService,
    );
  }
}
