import 'package:board_games_companion/pages/bg_stats/bg_stats_matching_page.dart';
import 'package:board_games_companion/utilities/bg_stats_matching.dart';
import 'package:board_games_companion/pages/bg_stats/bg_stats_export_page.dart';
import 'dart:convert';
import 'package:board_games_companion/pages/community/table_vote_card.dart';
import 'package:board_games_companion/pages/high_scores/high_scores_page.dart';
import 'package:board_games_companion/pages/high_scores/game_high_scores_page.dart';
import 'package:board_games_companion/utilities/community_news.dart';
import 'package:board_games_companion/stores/notification_center.dart';
import 'package:board_games_companion/services/app_updates.dart';
import 'package:board_games_companion/models/app_update.dart';
import 'package:board_games_companion/pages/notifications/update_dialog.dart';
import 'package:board_games_companion/pages/notifications/notifications_page.dart';
import 'package:board_games_companion/pages/community/community_history_card.dart';
import 'package:board_games_companion/utilities/shared_plays_converter.dart';
import 'package:board_games_companion/pages/player_statistics/player_statistics_view_model.dart';
import 'package:board_games_companion/pages/player_statistics/play_details_page.dart';
import 'package:board_games_companion/models/play_stats_filter.dart';
import 'package:board_games_companion/common/app_language.dart';
import 'package:board_games_companion/pages/playthroughs/move_game_section.dart';
import 'package:board_games_companion/pages/community/community_settings_page.dart';
import 'package:board_games_companion/pages/community/game_statistics_page.dart';
import 'package:board_games_companion/pages/community/game_comparison_page.dart';
import 'package:board_games_companion/common/app_icons.dart';
import 'package:board_games_companion/pages/playthroughs/pick_game_page.dart';
import 'package:board_games_companion/stores/game_owners_store.dart';
import 'package:board_games_companion/pages/collections/game_owners_row.dart';
// Renders the main statistics screens into build/screenshots, to review them without a phone.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:board_games_companion/pages/collections/all_crowns.dart';
import 'package:board_games_companion/pages/community/create_community_dialog.dart';
import 'package:board_games_companion/pages/community/community_account_page.dart';
import 'package:board_games_companion/stores/board_games_store.dart';
import 'package:board_games_companion/stores/community_store.dart';
import 'package:board_games_companion/injectable.dart';
import 'package:board_games_companion/widgets/start_guide/start_here.dart';
import 'package:board_games_companion/utilities/start_guide.dart';
import 'package:board_games_companion/services/bgg_token_service.dart';
import 'package:board_games_companion/pages/statistics/statistics_page.dart';
import 'package:board_games_companion/pages/bgg/bgg_page.dart';
import 'package:board_games_companion/models/games_layout.dart';
import 'package:board_games_companion/common/app_text.dart';
import 'package:board_games_companion/common/app_theme.dart';
import 'package:board_games_companion/models/community/community_models.dart';
import 'package:board_games_companion/pages/about/about_page.dart';
import 'package:board_games_companion/pages/bgg_sync/bgg_export_page.dart';
import 'package:board_games_companion/pages/bgg_sync/bgg_import_page.dart';
import 'package:board_games_companion/pages/community/add_guide_page.dart';
import 'package:board_games_companion/pages/community/add_photos_page.dart';
import 'package:board_games_companion/pages/community/community_details_page.dart';
import 'package:board_games_companion/pages/community/community_page.dart';
import 'package:board_games_companion/pages/community/game_table_form_page.dart';
import 'package:board_games_companion/pages/community/game_table_page.dart';
import 'package:board_games_companion/pages/community/member_statistics_page.dart';
import 'package:board_games_companion/pages/community/password_reset_page.dart';
import 'package:board_games_companion/pages/community/seats_view.dart';
import 'package:board_games_companion/pages/community/table_vote_page.dart';
import 'package:board_games_companion/pages/expansions/expansion_actions.dart';
import 'package:board_games_companion/pages/expansions/expansions_page.dart';
import 'package:board_games_companion/pages/finger_picker/finger_picker_page.dart';
import 'package:board_games_companion/pages/game_suggestions/game_suggestions_page.dart';
import 'package:board_games_companion/pages/home/home_page_drawer.dart';
import 'package:board_games_companion/pages/home/home_tab_bar.dart';
import 'package:board_games_companion/pages/player/player_page.dart';
import 'package:board_games_companion/pages/player/player_view_model.dart';
import 'package:board_games_companion/pages/player_statistics/player_games_page.dart';
import 'package:board_games_companion/pages/player_statistics/player_plays_page.dart';
import 'package:board_games_companion/pages/player_statistics/players_comparison_page.dart';
import 'package:board_games_companion/pages/player_statistics/players_ranking_page.dart';
import 'package:board_games_companion/pages/player_statistics/players_shared_games_page.dart';
import 'package:board_games_companion/pages/players/players_page.dart';
import 'package:board_games_companion/pages/players/players_view_model.dart';
import 'package:board_games_companion/pages/plays/plays_page.dart';
import 'package:board_games_companion/pages/profile/profile_page.dart';
import 'package:board_games_companion/pages/settings/bgg_section.dart';
import 'package:board_games_companion/pages/shelf_scan/shelf_scan_page.dart';
import 'package:board_games_companion/services/bgg_import_service.dart';
import 'package:board_games_companion/widgets/common/page_container.dart';
import 'package:board_games_companion/widgets/playthrough/expansions_selector.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart';
import 'package:mobx/mobx.dart' show ObservableList;
import 'package:mocktail/mocktail.dart';
import 'package:package_info_plus/package_info_plus.dart';

import '../test/mocks/play_test_data.dart';
import '../test/mocks/temporary_file_service.dart';
import '../test/mocks/fake_bgg_ranking.dart';
import '../test/mocks/app_fonts.dart';
import '../test/mocks/bgg_test_data.dart';
import '../test/mocks/collections_page_test_data.dart';
import '../test/mocks/expansions_test_data.dart';
import '../test/mocks/fake_community_server.dart';
import '../test/mocks/fake_shelf_server.dart';
import '../test/mocks/player_statistics_test_data.dart';
import 'package:board_games_companion/models/hive/player.dart';

class _ShelfPicker extends ImagePicker {
  @override
  Future<List<XFile>> pickMultiImage({
    double? maxWidth,
    double? maxHeight,
    int? imageQuality,
    int? limit,
    bool requestFullMetadata = true,
  }) async =>
      [XFile(File('assets/icons/eagle.png').absolute.path)];
}

void main() {
  const alex = PlayerStatisticsTestData.alex;
  const blake = PlayerStatisticsTestData.blake;
  final data = PlayerStatisticsTestData();
  final expansions = ExpansionsTestData();
  final friendsGames = ExpansionsTestData();
  for (final id in const ['1', '5']) {
    friendsGames.boardGames[id] =
        friendsGames.boardGames[id]!.copyWith(isOwned: false, isFriends: true);
  }
  final community = FakeCommunityServer();
  final newUserGuide = StartGuide(
    FakeCommunityServer().store,
    BggTokenService(TemporaryFileService()),
    PlayerStatisticsTestData().boardGamesStore,
  );
  final signedInServer = FakeCommunityServer();
  final noticeCenter = NotificationCenter(TemporaryFileService());
  final patchNotes = (jsonDecode(File('assets/patch_notes.json').readAsStringSync()) as List)
      .map((notes) => PatchNotes.fromJson(notes as Map<String, dynamic>))
      .toList();
  final historyServer = FakeCommunityServer()..recorderId = FakeCommunityServer.blakeId;
  final crownsServer = FakeCommunityServer()
    ..hasLastYear = true
    ..blakeName = 'NYX'
    ..pictureId = 'picture';
  final shelf = FakeShelfServer();
  final shelfWithoutKey = FakeShelfServer();
  setUpAll(() async {
    community.sharedToken = 'token';
    await crownsServer.store.signIn('alex@example.com', 'password');
    signedInServer
      ..blakeName = 'NYX'
      ..pictureId = 'picture';
    await signedInServer.store.signIn('alex@example.com', 'password');
    await signedInServer.store.loadCommunity(FakeCommunityServer.communityId);
    await signedInServer.playsStore.load(FakeCommunityServer.communityId);
    await noticeCenter.add(const [
      NewsItem(
        key: '1',
        channel: NewsChannel.invitations,
        title: 'Nyx invites you to a table',
        body: 'Ark Nova, Sat 2 Jan, 20:00, Chez Nyx',
      ),
      NewsItem(key: '2', channel: NewsChannel.app, title: 'Version 1.7 is available', body: 'Tap to update the app.'),
    ]);
    await noticeCenter.markAllAsRead();
    await noticeCenter.add(const [
      NewsItem(
        key: '3',
        channel: NewsChannel.plays,
        title: 'Play corrected',
        body: 'Ark Nova, 16 Mar 2025. Nyx has corrected it, and so your copy.',
      ),
      NewsItem(
        key: '4',
        channel: NewsChannel.newTables,
        title: 'New table in TN_Dice',
        body: 'Inferno, Sun 3 Jan, 15:00',
      ),
    ]);
    getIt.registerSingleton<NotificationCenter>(noticeCenter);
    await historyServer.store.signIn('alex@example.com', 'password');
    await historyServer.playsStore.loadAll();
    final nyx =
        signedInServer.ownersStore.ofUser(signedInServer.store.user(FakeCommunityServer.blakeId)!);
    await signedInServer.ownersStore.setOwners(ExpansionsTestData.settlers, [nyx]);
    await friendsGames.extrasStore.setGameOwners({
      '1': ['sami'],
    });
    getIt
      ..allowReassignment = true
      ..registerSingleton<GameOwnersStore>(signedInServer.ownersStore)
      ..registerSingleton<BoardGamesStore>(friendsGames.boardGamesStore);
    await community.store.signIn('alex@example.com', 'password');
    await shelf.saveKeys();
    await community.store.loadCommunity(FakeCommunityServer.communityId);
  });
  final owned = PlayerStatisticsTestData()..ownAllGames();

  setUpAll(() async {
    await loadAppFonts();
    await data.extrasStore.setMyPlayerId(alex.id);
    PackageInfo.setMockInitialValues(
      appName: 'TN Dice Companion',
      packageName: 'test',
      version: '0.1',
      buildNumber: '1',
      buildSignature: '',
    );
    when(() => data.boardGamesStore.allBoardGames).thenReturn(ObservableList.of([
      PlayerStatisticsTestData.highest.copyWith(id: '900', isOwned: true),
    ]));
  });

  final pages = <String, (Widget Function(), double)>{
    'players': (
      () => Scaffold(
            body: PageContainer(
              child: PlayersPage(viewModel: PlayersViewModel(data.playersStore, data.playthroughsStore)),
            ),
          ),
      700
    ),
    'player': (
      () => PlayerPage(
            viewModel: PlayerViewModel(data.playersStore)..setPlayer(blake),
            statisticsViewModel: data.viewModel,
            extrasStore: data.extrasStore,
          ),
      760
    ),
    'player_stats': (
      () => PlayerPage(
            viewModel: PlayerViewModel(data.playersStore)..setPlayer(blake),
            statisticsViewModel: data.viewModel,
            extrasStore: data.extrasStore,
          ),
      760
    ),
    'player_rivals': (
      () => PlayerPage(
            viewModel: PlayerViewModel(data.playersStore)..setPlayer(blake),
            statisticsViewModel: data.viewModel,
            extrasStore: data.extrasStore,
          ),
      760
    ),
    'profile': (
      () => ProfilePage(
            store: community.store,
            playsStore: community.playsStore,
            extrasStore: data.extrasStore,
            statisticsViewModel: data.viewModel,
          ),
      760
    ),
    'profile_activity': (
      () => ProfilePage(
            store: community.store,
            playsStore: community.playsStore,
            extrasStore: data.extrasStore,
            statisticsViewModel: data.viewModel,
          ),
      760
    ),
    'tabs': (
      () => const Scaffold(
            body: Column(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                SizedBox(width: 360, child: HomeTabBar(hasCommunity: false)),
                SizedBox(width: 360, child: HomeTabBar(hasCommunity: true, initialIndex: 5)),
              ],
            ),
          ),
      300
    ),
    'shelf_key': (
      () => ShelfScanPage(
            reader: shelfWithoutKey.reader,
            comparer: shelf.comparer,
            ownersStore: shelf.ownersStore,
          ),
      600
    ),
    'shelf': (
      () => ShelfScanPage(
            reader: shelf.reader,
            comparer: shelf.comparer,
            ownersStore: shelf.ownersStore,
            imagePicker: _ShelfPicker(),
          ),
      1450
    ),
    'friends_games': (() => Scaffold(body: createCollectionsPage(friendsGames, players: const [Player(id: 'sami', name: 'Sami')])), 650),
    'my_games': (() => Scaffold(body: createCollectionsPage(expansions)), 650),
    'picker': (() => const FingerPickerPage(), 700),
    'picker_first': (() => const FingerPickerPage(players: PlayTestData.players), 700),
    'bgg_import': (
      () => BggImportPage(
            player: blake,
            syncService: bggSyncService(friendPlaysXml),
            importService: BggImportService(
              data.playersStore,
              data.playthroughsStore,
              data.boardGamesStore,
              data.expansionsService,
            ),
            expansionsService: data.expansionsService,
            extrasStore: data.extrasStore,
            playersStore: data.playersStore,
            playthroughsStore: data.playthroughsStore,
          ),
      500
    ),
    'about': (() => const AboutPage(), 900),
    'drawer': (() => const Scaffold(body: HomePageDrawer()), 800),
    'bgg_export': (
      () => BggExportPage(
            syncService: bggSyncService(friendPlaysXml),
            expansionsService: data.expansionsService,
            extrasStore: data.extrasStore,
            playersStore: data.playersStore,
            playthroughsStore: data.playthroughsStore,
            scoresStore: data.scoresStore,
            boardGamesStore: data.boardGamesStore,
          ),
      600
    ),
    'community': (() => CommunityPage(
        store: community.store,
        playsStore: community.playsStore,
        mediaStore: community.mediaStore,
      ), 1500),
    'community_tables': (
      () => CommunityDetailsPage(
            store: community.store,
            playsStore: community.playsStore,
            mediaStore: community.mediaStore,
            communityId: FakeCommunityServer.communityId,
          ),
      700
    ),
    'community_pick': (
      () => PickGamePage(
            boardGamesStore: data.boardGamesStore,
            playthroughsStore: data.playthroughsStore,
            communityStore: community.store,
            communityPlaysStore: community.playsStore,
          ),
      640
    ),
    'community_games': (
      () => CommunityDetailsPage(
            store: community.store,
            playsStore: community.playsStore,
            mediaStore: community.mediaStore,
            communityId: FakeCommunityServer.communityId,
          ),
      700
    ),
    'community_history': (
      () => CommunityDetailsPage(
            store: community.store,
            playsStore: community.playsStore,
            mediaStore: community.mediaStore,
            communityId: FakeCommunityServer.communityId,
          ),
      700
    ),
    'seats': (
      () => Scaffold(
            body: Column(
              children: [
                for (final (seats, taken) in const [(4, 1), (6, 4), (8, 8), (12, 7)])
                  Padding(
                    padding: const EdgeInsets.all(8),
                    child: SeatsView(
                      size: const Size(380, 290),
                      seats: seats,
                      players: [
                        for (final name in const [
                          'awakarma', 'blake', 'casey', 'dan', 'eve', 'fay', 'gus', 'hal', //
                        ].take(taken))
                          CommunityUser(id: name, username: name),
                      ],
                      hostId: 'blake',
                      myId: 'casey',
                      championId: seats == 8 ? 'casey' : 'awakarma',
                      gameId: '',
                      imageUrl: 'assets/icons/eagle.png',
                      hasNames: true,
                    ),
                  ),
              ],
            ),
          ),
      1250
    ),
    'community_photos': (
      () => CommunityDetailsPage(
            store: community.store,
            playsStore: community.playsStore,
            mediaStore: community.mediaStore,
            communityId: FakeCommunityServer.communityId,
          ),
      800
    ),
    'community_guides': (
      () => CommunityDetailsPage(
            store: community.store,
            playsStore: community.playsStore,
            mediaStore: community.mediaStore,
            communityId: FakeCommunityServer.communityId,
          ),
      600
    ),
    'community_members': (
      () => CommunityDetailsPage(
            store: community.store,
            playsStore: community.playsStore,
            mediaStore: community.mediaStore,
            communityId: FakeCommunityServer.communityId,
          ),
      1500
    ),
    'member_statistics': (
      () => MemberStatisticsPage(
            playsStore: community.playsStore,
            user: const CommunityUser(id: FakeCommunityServer.blakeId, username: 'blake'),
            communityId: FakeCommunityServer.communityId,
          ),
      1800
    ),
    'add_photos': (
      () => AddPhotosPage(
            store: community.store,
            mediaStore: community.mediaStore,
            draft: const PhotosDraft(gameName: 'Brass'),
          ),
      1000
    ),
    'add_guide': (
      () => AddGuidePage(
            store: community.store,
            mediaStore: community.mediaStore,
            communityId: FakeCommunityServer.communityId,
          ),
      900
    ),
    'community_form': (
      () => GameTableFormPage(
            store: community.store,
            arguments: GameTableFormArguments(
              communityId: FakeCommunityServer.communityId,
              game: community.store.details(FakeCommunityServer.communityId)!.games.first,
            ),
            ownersStore: community.ownersStore,
          ),
      1420
    ),
    'community_table': (
      () => GameTablePage(
            store: community.store,
            playsStore: community.playsStore,
            mediaStore: community.mediaStore,
            boardGamesStore: data.boardGamesStore,
            playersStore: data.playersStore,
            tableId: 'mine',
            ownersStore: community.ownersStore,
          ),
      1500
    ),
    'community_vote': (
      () => GameTablePage(
            store: community.store,
            playsStore: community.playsStore,
            mediaStore: community.mediaStore,
            boardGamesStore: data.boardGamesStore,
            playersStore: data.playersStore,
            tableId: 'open',
            ownersStore: community.ownersStore,
          ),
      1000
    ),
    'community_vote_options': (
      () => TableVotePage(
            store: community.store,
            table: community.store.table('mine')!,
            kind: TableVoteKind.game,
          ),
      500
    ),
    'bgg_access': (
      () => Scaffold(
            body: BggSection(
              tokenService: community.tokenService,
              tokenStore: community.tokenStore,
              extrasStore: data.extrasStore,
              playersStore: data.playersStore,
            ),
          ),
      1200
    ),
    for (final name in const ['nyx_communities', 'nyx_friends', 'nyx_question'])
      name: (
        () {
          final server = signedInServer;
          return CommunityPage(
            store: server.store,
            playsStore: server.playsStore,
            mediaStore: server.mediaStore,
          );
        },
        900
      ),
    'nyx_create': (() => const Scaffold(body: CreateCommunityDialog()), 700),
    'nyx_account': (
      () => CommunityAccountPage(
            store: signedInServer.store,
            playsStore: signedInServer.playsStore,
            mediaStore: signedInServer.mediaStore,
          ),
      500
    ),
    'friends_games_by_owner': (
      () => Scaffold(body: createCollectionsPage(friendsGames, players: const [Player(id: 'sami', name: 'Sami')])),
      800
    ),
    'play_log': (() => PlayTestData().logPage(), 640),
    'play_log_old': (() => PlayTestData().logPage(), 900),
    'play_running': (() => PlayTestData().playPage(const Duration(hours: 1, minutes: 2)), 640),
    'play_paused': (() => PlayTestData().playPage(const Duration(minutes: 47)), 640),
    'play_finished': (
      () => PlayTestData().playPage(const Duration(hours: 1, minutes: 35), hasEnded: true),
      640
    ),
    'play_pick': (
      () {
        final data = PlayTestData().data;
        return PickGamePage(
          boardGamesStore: data.boardGamesStore,
          playthroughsStore: data.playthroughsStore,
        );
      },
      640
    ),
    'game_move': (
      () {
        final data = PlayTestData().data;
        return Scaffold(
          body: MoveGameSection(
            boardGameId: '1',
            boardGamesStore: data.boardGamesStore,
            playthroughsStore: data.playthroughsStore,
            expansionsService: data.expansionsService,
          ),
        );
      },
      200
    ),
    'games_crowns': (
      () => Scaffold(
            body: createCollectionsPage(
              ExpansionsTestData(),
              crowns: AllCrowns(store: crownsServer.store, playsStore: crownsServer.playsStore),
            ),
          ),
      900
    ),
    'statistics_my_crowns': (
      () => StatisticsPage(
            viewModel: data.viewModel,
            communityStore: crownsServer.store,
            playsStore: crownsServer.playsStore,
          ),
      900
    ),
    'nyx_menu': (
      () => CommunityDetailsPage(
            store: signedInServer.store,
            playsStore: signedInServer.playsStore,
            mediaStore: signedInServer.mediaStore,
            communityId: FakeCommunityServer.communityId,
          ),
      800
    ),
    'history_import': (
      () => Scaffold(body: CommunityHistoryCard(playsStore: historyServer.playsStore, canHide: true)),
      260
    ),
    'play_details': (
      () {
        final viewModel = PlayerStatisticsViewModel.shared(ConvertedSharedPlays(
          signedInServer.playsStore.of(FakeCommunityServer.communityId)!.plays,
        ));
        final player = viewModel.player(FakeCommunityServer.alexId)!;
        return PlayDetailsPage(
          viewModel: viewModel,
          play: viewModel.plays(player, const PlayStatsFilter()).first,
          communityStore: signedInServer.store,
        );
      },
      600
    ),
    'patch_notes': (
      () => Scaffold(body: PatchNotesDialog(versions: patchNotes)),
      900
    ),
    'update': (
      () => Scaffold(
            body: UpdateDialog(
              updates: AppUpdates(TemporaryFileService(), noticeCenter),
              update: AppUpdate(
                version: '1.7',
                build: 200,
                url: Uri.parse('https://example.com'),
                size: 1,
                sha256: '',
                patchNotes: patchNotes.first,
              ),
            ),
          ),
      800
    ),
    'notifications': (() => NotificationsPage(center: noticeCenter), 700),
    'vote_proposals': (
      () => Scaffold(
            body: TableVoteCard(
              store: signedInServer.store,
              kind: TableVoteKind.game,
              table: GameTable.fromJson({
                'id': 'vote',
                'community_id': FakeCommunityServer.communityId,
                'community': {'name': 'TNDice'},
                'host_id': FakeCommunityServer.blakeId,
                'game_id': null,
                'game_name': 'Brass',
                'starts_at': DateTime(2099).toIso8601String(),
                'location': '',
                'notes': '',
                'seats': 4,
                'visibility': 'open',
                'is_cancelled': false,
                'players': [
                  for (final name in ['alex', 'blake', 'casey'])
                    {'user_id': '$name-id', 'status': 'joined', 'profile': {'username': name}},
                ],
                'options': [
                  for (final (index, name) in ['Ark Nova', 'Brass', 'Inis', 'Root'].indexed)
                    {
                      'id': name,
                      'kind': 'game',
                      'game_id': null,
                      'game_name': name,
                      'starts_at': null,
                      'proposed_by': [null, null, 'alex-id', 'casey-id'][index],
                      'votes': [
                        {
                          'user_id': index == 2 ? 'alex-id' : 'casey-id',
                          'profile': {'username': index == 2 ? 'alex' : 'casey'},
                        },
                      ],
                    },
                ],
              }),
            ),
          ),
      620
    ),
    'bg_stats': (
      () => BgStatsExportPage(
            playersStore: data.playersStore,
            playthroughsStore: data.playthroughsStore,
            scoresStore: data.scoresStore,
            boardGamesStore: data.boardGamesStore,
            extrasStore: data.extrasStore,
            fileService: TemporaryFileService(),
          ),
      1150
    ),
    'bg_stats_ready': (
      () => BgStatsExportPage(
            playersStore: data.playersStore,
            playthroughsStore: data.playthroughsStore,
            scoresStore: data.scoresStore,
            boardGamesStore: data.boardGamesStore,
            extrasStore: data.extrasStore,
            fileService: TemporaryFileService(),
            matching: bgStatsMatching(data),
          ),
      1400
    ),
    'bg_stats_players': (
      () => BgStatsMatchingPage(matching: bgStatsMatching(data)),
      700
    ),
    'bg_stats_plays': (
      () => BgStatsMatchingPage(
            matching: bgStatsMatching(data),
            initialPart: BgStatsPart.plays,
          ),
      700
    ),
    'high_scores': (
      () => HighScoresPage(
            store: signedInServer.store,
            playsStore: signedInServer.playsStore,
            phoneViewModel: data.viewModel,
          ),
      800
    ),
    'high_scores_me': (
      () => HighScoresPage(
            store: signedInServer.store,
            playsStore: signedInServer.playsStore,
            phoneViewModel: data.viewModel,
            isMine: true,
          ),
      800
    ),
    'game_high_scores': (
      () => GameHighScoresPage(
            viewModel: data.viewModel,
            boardGame: PlayerStatisticsTestData.highest,
            nameOf: (player) => player.name ?? '',
            myId: alex.id,
          ),
      900
    ),
    'shared_plays': (
      () {
        final viewModel = PlayerStatisticsViewModel.shared(ConvertedSharedPlays(
          signedInServer.playsStore.of(FakeCommunityServer.communityId)!.plays,
        ));
        return PlayerPlaysPage(
          viewModel: viewModel,
          player: viewModel.player(FakeCommunityServer.alexId)!,
        );
      },
      800
    ),
    'nyx_stats': (
      () => CommunityDetailsPage(
            store: signedInServer.store,
            playsStore: signedInServer.playsStore,
            mediaStore: signedInServer.mediaStore,
            communityId: FakeCommunityServer.communityId,
          ),
      2300
    ),
    'nyx_home': (
      () => CommunityDetailsPage(
            store: signedInServer.store,
            playsStore: signedInServer.playsStore,
            mediaStore: signedInServer.mediaStore,
            communityId: FakeCommunityServer.communityId,
          ),
      700
    ),
    'nyx_settings': (
      () => CommunitySettingsPage(
            store: signedInServer.store,
            playsStore: signedInServer.playsStore,
            mediaStore: signedInServer.mediaStore,
            communityId: FakeCommunityServer.communityId,
          ),
      1100
    ),
    'nyx_compare': (
      () => GameComparisonPage(
            store: signedInServer.store,
            playsStore: signedInServer.playsStore,
            gameName: 'Brass',
          ),
      500
    ),
    'nyx_my_stats': (
      () => GameStatisticsPage(
            store: signedInServer.store,
            playsStore: signedInServer.playsStore,
            viewModel: signedInServer.data.viewModel,
            communityId: FakeCommunityServer.communityId,
            gameName: 'Brass',
          ),
      1000
    ),
    'nyx_collection': (
      () => MemberStatisticsPage(
            playsStore: signedInServer.playsStore,
            user: signedInServer.store.user(FakeCommunityServer.blakeId)!,
            opensCollection: true,
          ),
      800
    ),
    'nyx_owners': (
      () => Scaffold(
            body: PageContainer(
              child: GameOwnersRow(
                ownersStore: signedInServer.ownersStore,
                boardGamesStore: friendsGames.boardGamesStore,
                boardGameId: '1',
              ),
            ),
          ),
      200
    ),
    'nyx_crowns': (
      () => CommunityDetailsPage(
            store: crownsServer.store,
            playsStore: crownsServer.playsStore,
            mediaStore: crownsServer.mediaStore,
            communityId: FakeCommunityServer.communityId,
          ),
      900
    ),
    'password_reset': (
      () => PasswordResetPage(store: FakeCommunityServer().store, email: 'alex@example.com'),
      400
    ),
    'community_sign_in': (
      () {
        final server = FakeCommunityServer();
        return CommunityPage(
          store: server.store,
          playsStore: server.playsStore,
          mediaStore: server.mediaStore,
        );
      },
      600
    ),
    'suggestions': (
      () => GameSuggestionsPage(
            boardGamesStore: owned.boardGamesStore,
            playthroughsStore: owned.playthroughsStore,
            playersStore: owned.playersStore,
            extrasStore: data.extrasStore,
            expansionsService: owned.expansionsService,
          ),
      800
    ),
    'suggestions_random': (
      () => GameSuggestionsPage(
            boardGamesStore: owned.boardGamesStore,
            playthroughsStore: owned.playthroughsStore,
            playersStore: owned.playersStore,
            extrasStore: data.extrasStore,
            expansionsService: owned.expansionsService,
          ),
      800
    ),
    for (final name in const [
      'statistics',
      'statistics_stats',
      'statistics_by_game',
      'statistics_ranking',
      'statistics_compare',
    ])
      name: (
        () => StatisticsPage(
              viewModel: data.viewModel,
              communityStore: community.store,
              playsStore: community.playsStore,
            ),
        900
      ),
    for (final name in const [
      'bgg_ranking',
      'bgg_small_photos',
      'bgg_list',
      'bgg_hot',
      'bgg_loading',
      'bgg_incomplete',
    ])
      name: (
        () {
          final bgg = FakeBggRanking()
            ..isSlow = name == 'bgg_loading'
            ..idOfNewGame = name == 'bgg_incomplete' ? '?' : FakeBggRanking.newGameId;
          return Scaffold(
            body: BggPage(
              hotViewModel: bgg.hotViewModel,
              rankingStore: bgg.createStore(),
              boardGamesStore: bgg.data.boardGamesStore,
              playthroughsStore: bgg.data.playthroughsStore,
            ),
          );
        },
        850
      ),
    'start_here': (
      () => Scaffold(
            appBar: AppBar(leading: const StartHereMenuButton()),
            body: SingleChildScrollView(child: StartHere(guide: newUserGuide)),
          ),
      1000
    ),
    'start_empty': (
      () {
        final nothing = ExpansionsTestData()..boardGames.clear();
        getIt
          ..registerSingleton<CommunityStore>(FakeCommunityServer().store)
          ..registerSingleton<BggTokenService>(BggTokenService(TemporaryFileService()))
          ..registerSingleton<BoardGamesStore>(nothing.boardGamesStore);
        return Scaffold(drawer: const Drawer(), body: createCollectionsPage(nothing));
      },
      1700
    ),
    'start_drawer': (() => Scaffold(body: HomePageDrawer(guide: newUserGuide)), 900),
    'plays_tab': (
      () => Scaffold(body: PageContainer(child: PlaysPage(viewModel: data.playsViewModel()))),
      900
    ),
    'shared_games': (
      () => PlayersSharedGamesPage(viewModel: data.viewModel, player: alex, opponent: blake),
      600
    ),
    'never_together': (
      () => PlayersSharedGamesPage(
            viewModel: data.viewModel,
            player: blake,
            opponent: PlayerStatisticsTestData.casey,
            isTogether: false,
          ),
      600
    ),
    'expansions': (
      () => ExpansionsPage(
            expansionsService: expansions.expansionsService,
            boardGamesStore: expansions.boardGamesStore,
          ),
      800
    ),
    'expansions_selector': (
      () => Scaffold(
            body: ListView(
              children: [
                ExpansionsSelector(
                  baseGameId: '1',
                  expansionsService: expansions.expansionsService,
                  selectedIds: const {'2'},
                  onChanged: (_) {},
                ),
                ExpansionNotice(
                  boardGame: ExpansionsTestData.seafarers,
                  expansionsService: expansions.expansionsService,
                  onChanged: (_) {},
                ),
                ExpansionBaseGameCard(
                  boardGame: ExpansionsTestData.unknown,
                  expansionsService: expansions.expansionsService,
                ),
              ],
            ),
          ),
      600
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

  const frenchPages = [
    'community_history',
    'community_pick',
    'picker_first',
    'play_details',
    'shared_plays',
    'vote_proposals',
    'bg_stats',
    'bg_stats_ready',
    'bg_stats_players',
    'bg_stats_plays',
    'high_scores',
    'high_scores_me',
    'game_high_scores',
    'patch_notes',
    'update',
    'notifications',
    'history_import',
    'start_empty',
    'start_drawer',
    'player_stats',
    'play_log',
    'nyx_home',
    'nyx_stats',
    'nyx_settings',
    'plays_tab',
  ];
  for (final name in frenchPages) {
    if (pages[name] case final page?) {
      pages['${name}_fr'] = page;
    }
  }

  for (final page in pages.entries) {
    testWidgets(page.key, (tester) async {
      if (page.key.endsWith('_fr')) {
        await tester.runAsync(initializeDates);
        changeLanguage(AppLanguage.french);
        addTearDown(() => changeLanguage(AppLanguage.english));
      }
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
      if (page.key == 'picker') {
        // The picker keeps pulsing, so it never settles
        await tester.tap(find.text('2 teams'));
        await tester.pump(const Duration(seconds: 1));
        await tester.tap(find.text('2 teams').last);
        await tester.pump(const Duration(seconds: 1));
        for (final (index, position)
            in const [Offset(90, 260), Offset(300, 330), Offset(110, 520), Offset(290, 590)]
                .indexed) {
          await tester.startGesture(position, pointer: 20 + index);
        }
        await tester.pump(FingerPickerPage.holdDuration);
        await tester.pump(const Duration(milliseconds: 400));
      } else if (page.key == 'picker_first') {
        for (final (index, position)
            in const [Offset(90, 200), Offset(300, 270), Offset(150, 420)].indexed) {
          await tester.startGesture(position, pointer: 20 + index);
        }
        await tester.pump(FingerPickerPage.holdDuration);
        await tester.pump(const Duration(milliseconds: 400));
      } else {
        await tester.pump(const Duration(seconds: 1));
        await tester.pump(const Duration(seconds: 1));
        final tabs = {
          'community_games': AppText.communityGames,
          'community_tables': AppText.communityTables,
          'community_history': AppText.communityPlays,
          'community_photos': AppText.communityPhotos,
          'community_guides': AppText.communityGuides,
          'community_members': AppText.communityMembers,
        };
        if (page.key == 'community_pick') {
          await tester.tap(find.text(AppText.logGameFilterCommunity));
        }
        final tab = tabs[page.key];
        if (tab != null) {
          await tester.ensureVisible(find.widgetWithText(Tab, tab));
          await tester.pump(const Duration(seconds: 1));
          await tester.tap(find.widgetWithText(Tab, tab));
        }
        if (page.key.startsWith('nyx_')) {
          signedInServer
            ..asksAboutPlays = false
            ..hasManyGames = page.key == 'nyx_stats';
          for (var i = 0; i < 10; i++) {
            await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
            await tester.pump(const Duration(milliseconds: 400));
          }
          final target = switch (page.key) {
            'nyx_friends' => find.textContaining(AppText.communityTabFriends),
            'nyx_crowns' => find.widgetWithText(Tab, AppText.championCrowns),
            'nyx_question' => find.text(AppText.communityAccept),
            'nyx_menu' => find.text('Brass'),
            'nyx_stats' => find.widgetWithText(Tab, AppText.communityStats),
            _ => null,
          };
          if (target != null) {
            signedInServer.asksAboutPlays = page.key == 'nyx_question';
            await tester.ensureVisible(target.first);
            await tester.pump(const Duration(seconds: 1));
            await tester.tap(target.first);
            for (var i = 0; i < 10; i++) {
              await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
              await tester.pump(const Duration(milliseconds: 400));
            }
          }
        }
        if (page.key.startsWith('community_') ||
            const {'seats', 'member_statistics', 'profile', 'profile_activity'}.contains(page.key)) {
          for (var i = 0; i < 25; i++) {
            await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
            await tester.pump(const Duration(milliseconds: 400));
          }
        }
        if (page.key.startsWith('shared_plays')) {
          await tester.tap(find.text(AppText.playSearchFilters));
          await tester.pumpAndSettle();
        }
        if (page.key == 'shelf') {
          for (final text in [AppText.photosFromGallery, AppText.shelfRead]) {
            await tester.tap(find.text(text));
            for (var i = 0; i < 25; i++) {
              await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
              await tester.pump(const Duration(milliseconds: 400));
            }
          }
        }
        if (page.key.startsWith('bgg_') && !const {'bgg_import', 'bgg_export', 'bgg_access'}.contains(page.key)) {
          gamesLayout.value = switch (page.key) {
            'bgg_small_photos' => GamesLayout.smallPhotos,
            'bgg_list' => GamesLayout.list,
            _ => GamesLayout.photos,
          };
          for (var i = 0; i < 15; i++) {
            await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
            await tester.pump(const Duration(milliseconds: 400));
          }
        }
        final newTabs = {
          'bgg_hot': AppText.bggHotTab,
          'statistics_stats': AppText.playerTabStats,
          'statistics_by_game': AppText.statisticsByGameTab,
          'statistics_ranking': AppText.playersRankingPageTitle,
          'statistics_my_crowns': AppText.crownsMine,
          'statistics_compare': AppText.playersComparisonPageTitle,
        };
        if (newTabs[page.key] case final title?) {
          await tester.ensureVisible(find.widgetWithText(Tab, title));
          await tester.pump(const Duration(seconds: 1));
          await tester.tap(find.widgetWithText(Tab, title));
          for (var i = 0; i < 10; i++) {
            await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
            await tester.pump(const Duration(milliseconds: 400));
          }
        }
        if (page.key == 'suggestions_random') {
          await tester.tap(find.text(AppText.suggestionsRandomTab));
          await tester.pump(const Duration(seconds: 1));
          await tester.pump(const Duration(seconds: 1));
        }
        if (page.key.startsWith('play_')) {
          Future<void> wait() async {
            for (var i = 0; i < 6; i++) {
              await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 80)));
              await tester.pump(const Duration(milliseconds: 300));
            }
          }

          await wait();
          final target = switch (page.key) {
            'play_log_old' => find.text(AppText.playthroughsLogTimelineInThePastName),
            'play_paused' => find.text(AppText.playPause),
            'play_running' => find.byIcon(AppIcons.menu),
            _ => null,
          };
          if (target != null) {
            await tester.tap(target);
            await wait();
          }
        }
        if (page.key == 'games_crowns') {
          await tester.tap(find.text(AppText.championCrowns));
          for (var i = 0; i < 10; i++) {
            await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
            await tester.pump(const Duration(milliseconds: 400));
          }
        }
        if (page.key.startsWith('friends_games')) {
          await tester.tap(find.text(AppText.friendsCollectionToggleButtonText));
          await tester.pump(const Duration(seconds: 1));
          await tester.pump(const Duration(seconds: 1));
        }
        if (page.key == 'friends_games_by_owner') {
          await tester.tap(find.text(AppText.ownersByGame));
          await tester.pump();
          await tester.pump(const Duration(seconds: 1));
          await tester.tap(find.text(AppText.ownersByFriend).last);
          await tester.pump(const Duration(seconds: 1));
          await tester.pump(const Duration(seconds: 1));
        }
        final statisticsTabs = {
          'player_stats': AppText.playerTabStats,
          'player_rivals': AppText.playerTabRivals,
          'profile_activity': AppText.playerTabActivity,
        };
        final statisticsTab = statisticsTabs[page.key];
        if (statisticsTab != null) {
          await tester.tap(find.widgetWithText(Tab, statisticsTab));
          await tester.pump(const Duration(seconds: 1));
          await tester.pump(const Duration(seconds: 1));
        }
        if (page.key == 'bgg_access') {
          await tester.tap(find.text(AppText.settingsBggWhatTitle));
          await tester.tap(find.text(AppText.settingsBggHowTitle));
          await tester.pump(const Duration(seconds: 1));
          await tester.pump(const Duration(seconds: 1));
        }
        if (page.key == 'plays_tab') {
          await tester.tap(find.text(AppText.playSearchFilters));
          await tester.pump(const Duration(seconds: 1));
        }
      }
      await tester.runAsync(() async {
        final boundary = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
        final image = await boundary.toImage();
        final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
        File('build/screenshots/${page.key}.png')
          ..createSync(recursive: true)
          ..writeAsBytesSync(bytes!.buffer.asUint8List());
      });
      if (page.key == 'bgg_loading') {
        // Until it gives up on BGG
        for (var i = 0; i < 6; i++) {
          await tester.pump(const Duration(seconds: 20));
        }
      }
    });
  }
}

/// Blake has another name in Board Game Stats, and Casey isn't there.
BgStatsMatching bgStatsMatching(PlayerStatisticsTestData data) {
  final plays = data.playthroughs.take(3).toList();
  return BgStatsMatching(
    backup: BgStatsBackup(
      players: const [
        BgStatsEntry({'id': 1, 'uuid': 'A', 'name': 'Alex'}),
        BgStatsEntry({'id': 2, 'uuid': 'B', 'name': 'Bedis'}),
      ],
      games: const [
        BgStatsEntry({'id': 1, 'uuid': 'G', 'name': 'Fewest Points'}),
        BgStatsEntry({
          'id': 2,
          'uuid': 'H',
          'name': 'The Very Long Name of a Board Game (Second Edition)',
        }),
      ],
      plays: [
        for (final play in plays)
          BgStatsPlay(
            uuid: play.id,
            gameId: play.boardGameId == PlayerStatisticsTestData.lowest.id ? 1 : 2,
            date: play.startDate,
            pointsByPlayer: {
              for (final (index, id) in play.playerIds.take(2).indexed)
                index + 1: data.scores
                    .firstWhere((score) => score.playthroughId == play.id && score.playerId == id)
                    .score,
            },
          ),
      ],
    ),
    playersById: data.playersStore.playersById,
    boardGamesById: data.boardGamesStore.allBoardGamesMap,
    playthroughs: data.playthroughs,
    scores: data.scores,
  );
}
