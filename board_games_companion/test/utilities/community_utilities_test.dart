import 'package:board_games_companion/models/hive/playthrough_note.dart';
import 'package:board_games_companion/utilities/community_history_planner.dart';
import 'package:board_games_companion/models/hive/playthrough.dart';
import 'package:board_games_companion/models/hive/board_game_details.dart';
import 'package:board_games_companion/common/enums/game_family.dart';
import 'dart:typed_data';

import 'package:board_games_companion/models/community/community_models.dart';
import 'package:board_games_companion/models/community/game_champion.dart';
import 'package:board_games_companion/models/community/shared_play.dart';
import 'package:board_games_companion/models/play_stats_filter.dart';
import 'package:board_games_companion/pages/player_statistics/player_statistics_view_model.dart';
import 'package:board_games_companion/utilities/community_news.dart';
import 'package:board_games_companion/utilities/game_champions_calculator.dart';
import 'package:board_games_companion/utilities/photo_cleaner.dart';
import 'package:board_games_companion/utilities/seats_calculator.dart';
import 'package:board_games_companion/utilities/shared_plays_converter.dart';
import 'package:board_games_companion/utilities/video_link.dart';
import 'package:flutter_test/flutter_test.dart';

import '../mocks/player_statistics_test_data.dart';

void main() {
  group('seats', () {
    CommunityGame game(
      String id,
      String name,
      int? maxPlayers, {
      bool isExpansion = false,
      Set<String> baseGameIds = const {},
    }) =>
        CommunityGame(
          id: id,
          ids: {id},
          name: name,
          owners: const [],
          maxPlayers: maxPlayers,
          isExpansion: isExpansion,
          baseGameIds: baseGameIds,
        );
    final eclipse = game('1', 'Eclipse', 6);
    final secondDawn = game('2', 'Eclipse: Second Dawn for the Galaxy', 6);

    test('GIVEN no expansion WHEN calculating THEN the game decides', () {
      expect(calculateSeatLimit(secondDawn, [eclipse, secondDawn])!.seats, 6);
      expect(calculateSeatLimit(game('3', 'Homemade', 1), []), isNull);
      expect(calculateSeatLimit(game('3', 'Homemade', null), []), isNull);
    });

    test('GIVEN an expansion WHEN calculating THEN it only counts for its own game', () {
      final expansion = game(
        '4',
        'Eclipse: Second Dawn for the Galaxy – More Players',
        8,
        isExpansion: true,
      );
      final games = [eclipse, secondDawn, expansion, game('5', 'Eclip', 2)];
      expect(calculateSeatLimit(secondDawn, games)!.seats, 8);
      expect(calculateSeatLimit(eclipse, games)!.seats, 6);
      expect(calculateSeatLimit(games.last, games)!.seats, 2);
    });

    test('GIVEN an expansion linked by hand WHEN calculating THEN its name does not matter', () {
      final expansion = game('4', 'Big Box', 8, isExpansion: true, baseGameIds: {'2'});
      expect(calculateSeatLimit(secondDawn, [expansion])!.expansion, expansion);
      expect(calculateSeatLimit(eclipse, [expansion])!.expansion, isNull);
    });
  });

  group('champions', () {
    SharedPlay play(int index, String winnerId, {bool isCoop = false}) => SharedPlay.fromJson({
          'recorder_id': 'a',
          'play_id': '$index',
          'game_id': '1',
          'game_name': 'Brass ',
          'image_url': null,
          'is_coop': isCoop,
          'is_lowest': false,
          'played_at': DateTime.utc(2026, 1, index + 1).toIso8601String(),
          'seconds': 60,
          'players': [
            for (final id in ['a', 'b'])
              {
                'user_id': id,
                'username': id,
                if (isCoop) 'win': true else 'points': id == winnerId ? 2 : 1,
              },
          ],
        });
    GameChampion? championOf(String winners, {bool isCoop = false}) => calculateGameChampions([
          for (final (index, winner) in winners.split('').indexed)
            play(index, winner, isCoop: isCoop),
        ], 2026)[championKeyOf('brass')];

    test('GIVEN two years WHEN calculating THEN the crowns start again', () {
      SharedPlay nextYear(SharedPlay play) => SharedPlay(
            recorderId: play.recorderId,
            playId: 'next${play.playId}',
            gameId: play.gameId,
            gameName: play.gameName,
            imageUrl: null,
            isCoop: false,
            isLowest: false,
            playedAt: DateTime(2027, 1, play.playedAt.day),
            duration: play.duration,
            players: play.players,
          );
      final oldPlays = [for (var i = 0; i < 9; i++) play(i, 'a')];
      final key = championKeyOf('brass');

      // Nothing was played yet
      final unplayed =
          calculateGameStandings(oldPlays, 2027, hasUnplayedGames: true).single;
      expect(unplayed.best, isNull);
      expect(unplayed.hasChampion, isFalse);
      expect(unplayed.previousChampion!.user.id, 'a');
      expect(calculateGameStandings(oldPlays, 2027), isEmpty);

      final plays = [...oldPlays, for (var i = 0; i < 3; i++) nextYear(play(i, 'b'))];
      final champions = calculateChampionsByYear(plays);
      expect(champions[2026]![key]!.user.id, 'a');
      expect(champions[2027]![key]!.user.id, 'b');
      expect(champions[2027]![key]!.record.plays, 3);
      expect(champions[null]![key]!.user.id, 'a');
      expect(champions[null]![key]!.record.plays, 12);
      final allTime = calculateGameStandings(plays, null).single;
      expect(allTime.plays, 12);
      expect(allTime.previousChampion, isNull);
      final standing = calculateGameStandings(plays, 2027, hasUnplayedGames: true).single;
      expect(standing.best!.user.id, 'b');
      expect(standing.previousChampion!.user.id, 'a');
    });

    test('GIVEN plays that I have noted WHEN importing THEN only the missing ones are found', () {
      final evening = play(0, 'a');
      final secondGame = SharedPlay(
        recorderId: evening.recorderId,
        playId: 'second',
        gameId: evening.gameId,
        gameName: evening.gameName,
        imageUrl: null,
        isCoop: false,
        isLowest: false,
        playedAt: evening.playedAt.add(const Duration(hours: 1)),
        duration: evening.duration,
        players: evening.players.reversed.toList(),
      );
      // Not the one who has recorded them
      final me = evening.players.last.user!.id;
      List<SharedPlay> find({
        List<Playthrough> mine = const [],
        Map<String, String> imported = const {},
        String? userId,
      }) =>
          findPlaysToImport(
            plays: [evening, secondGame, play(1, 'b')],
            userId: userId ?? me,
            importedIds: imported.values.toSet(),
            importedPlaythroughIds: imported.keys.toSet(),
            playthroughs: mine,
            boardGamesById: const {},
            replacedGames: const {},
          );
      Playthrough mine(String id) => Playthrough(
            id: id,
            boardGameId: evening.gameId,
            playerIds: [for (final _ in evening.players) 'p'],
            scoreIds: const [],
            startDate: evening.playedAt,
          );

      expect(find(), hasLength(3));
      expect(find().first.playedAt.isBefore(find().last.playedAt), isFalse);
      // One of the two of that evening
      expect(find(mine: [mine('x')]), hasLength(2));
      expect(find(mine: [mine('x'), mine('y')]).single.id, play(1, 'b').id);
      expect(find(userId: 'nobody'), isEmpty);
      expect(find(imported: {'copy': play(1, 'b').id}), hasLength(2));
      expect(
        createSharedPlays(
          myUserId: 'me',
          userIdsByPlayerId: const {'p': 'friend'},
          playthroughs: [mine('x')],
          scores: const [],
          boardGamesById: {
            evening.gameId: BoardGameDetails(id: evening.gameId, name: evening.gameName),
          },
          firstPlayerIds: const {},
          importedIds: const {'x'},
        ),
        isEmpty,
      );
    });

    test('GIVEN the same play on two phones WHEN looking for mine THEN it is found', () {
      final original = play(0, 'a');
      final copy = SharedPlay(
        recorderId: 'other',
        playId: 'copy',
        gameId: 'x',
        gameName: original.gameName,
        imageUrl: null,
        isCoop: false,
        isLowest: false,
        playedAt: original.playedAt,
        duration: original.duration,
        players: original.players,
      );
      final converted = ConvertedSharedPlays([original, copy]);
      expect(converted.playthroughs, hasLength(1));
      final id = converted.playthroughs.single.id;
      expect(converted.recordedPlayId(id, 'other'), 'copy');
      expect(converted.recordedPlayId(id, original.recorderId), original.playId);
      expect(converted.recordedPlayId(id, 'nobody'), isNull);
    });

    test('GIVEN phones that disagree WHEN converting THEN the order of the plays is not important',
        () {
      SharedPlay lowest(SharedPlay play) => SharedPlay(
            recorderId: 'b',
            playId: 'x${play.playId}',
            gameId: play.gameId,
            gameName: play.gameName,
            imageUrl: null,
            isCoop: false,
            isLowest: true,
            playedAt: play.playedAt.add(const Duration(days: 90)),
            duration: play.duration,
            players: play.players,
          );
      final plays = [lowest(play(0, 'a')), play(1, 'a'), play(2, 'b')];
      for (final order in [plays, plays.reversed.toList()]) {
        expect(
          ConvertedSharedPlays(order).boardGamesById.values.single.settings!.gameFamily,
          GameFamily.HighestScore,
        );
      }
    });

    test('GIVEN plays WHEN somebody wins more than 60% THEN they wear the crown', () {
      final champion = championOf('aab')!;
      expect(champion.user.id, 'a');
      expect(champion.record.wins, 2);
      expect(champion.record.plays, 3);
    });

    test('GIVEN too few wins or plays WHEN looking for a champion THEN there is none', () {
      expect(championOf('aa'), isNull);
      expect(championOf('aaabb'), isNull);
      expect(championOf('abab'), isNull);
      expect(championOf('aaa', isCoop: true), isNull);
    });
  });

  group('shared plays', () {
    final data = PlayerStatisticsTestData();
    const userIds = {'alex': 'alex-id', 'blake': 'blake-id'};
    List<Json> create() => createSharedPlays(
          myUserId: 'alex-id',
          userIdsByPlayerId: userIds,
          playthroughs: data.playthroughs,
          scores: data.scores,
          boardGamesById: data.boardGamesStore.allBoardGamesMap,
          firstPlayerIds: const {'play0': 'blake'},
        );
    SharedPlay toPlay(Json json, {String recorderId = 'alex-id', bool hasBlake = true}) =>
        SharedPlay.fromJson({
          ...json,
          'recorder_id': recorderId,
          'players': [
            for (final player in (json['players'] as List<dynamic>).cast<Json>())
              hasBlake || player['user_id'] != 'blake-id'
                  ? {...player, 'username': player['user_id']}
                  : ({...player}..remove('user_id')),
          ],
        });

    test('GIVEN plays of this phone WHEN sharing them THEN the statistics stay the same', () {
      final local = data.viewModel;
      final shared = PlayerStatisticsViewModel.shared(ConvertedSharedPlays(create().map(toPlay)));
      final expected = local.statistics(PlayerStatisticsTestData.blake, const PlayStatsFilter())!;
      final actual = shared.statistics(shared.player('blake-id')!, const PlayStatsFilter())!;
      expect(actual.totalPlays, expected.totalPlays);
      expect(actual.competitiveRecord.wins, expected.competitiveRecord.wins);
      expect(actual.competitiveRecord.plays, expected.competitiveRecord.plays);
      expect(actual.coopRecord.wins, expected.coopRecord.wins);
      expect(actual.totalPlaytimeInSeconds, expected.totalPlaytimeInSeconds);
      expect(actual.games.length, expected.games.length);
      expect(
        actual.headToHeadRecords.single.wins,
        expected.headToHeadRecords.firstWhere((record) => record.opponent.id == 'alex').wins,
      );
    });

    test('GIVEN names, notes and expansions WHEN sharing THEN they arrive', () {
      final playthrough = data.playthroughs.first.copyWith(notes: [
        PlaythroughNote(id: 'n', text: 'x' * 1500, createdAt: DateTime(2026)),
      ]);
      final json = createSharedPlays(
        myUserId: 'alex-id',
        userIdsByPlayerId: const {'alex': 'alex-id'},
        playthroughs: [playthrough],
        scores: data.scores,
        boardGamesById: data.boardGamesStore.allBoardGamesMap,
        firstPlayerIds: const {},
        isEverything: true,
        namesByPlayerId: const {'blake': ' Blake '},
        expansionIds: {
          playthrough.id: [PlayerStatisticsTestData.coop.id, 'gone'],
        },
      ).single;
      final play = toPlay(json);
      expect(play.notes!.single.text, hasLength(1000));
      expect(play.expansions!.single.text, PlayerStatisticsTestData.coop.name);
      expect(play.players.map((player) => player.guestName), contains('Blake'));

      final converted = ConvertedSharedPlays([play]);
      expect(converted.members.map((player) => player.id), ['alex-id']);
      expect(converted.playersById.values.map((player) => player.name), contains('Blake'));
      expect(
        PlayerStatisticsViewModel.shared(converted).expansionNames(play.id),
        [PlayerStatisticsTestData.coop.name],
      );
    });

    test('GIVEN players without a name WHEN sharing THEN they stay unknown', () {
      final json = create().toString();
      expect(json, isNot(contains('Casey')));
      expect(json, isNot(contains('casey')));
      expect(json, isNot(contains('Longfellow')));
    });

    test('GIVEN the same evening on two phones WHEN merging THEN it counts once', () {
      final play = create().first;
      expect(withoutDuplicates([toPlay(play), toPlay(play, recorderId: 'blake-id')]), hasLength(1));
      // The same play seen from two communities, one of which hides Blake
      expect(
        withoutDuplicates([toPlay(play, hasBlake: false), toPlay(play)]).single.numberOfMembers,
        2,
      );
      // Twice on one phone really is twice
      final again = {...play, 'play_id': 'again'};
      expect(
        withoutDuplicates([toPlay(play), toPlay(again), toPlay(play, recorderId: 'blake-id')]),
        hasLength(2),
      );
    });
  });

  test('GIVEN pasted links WHEN reading them THEN videos of YouTube are recognized', () {
    const id = 'dQw4w9WgXcQ';
    for (final link in [
      'https://www.youtube.com/watch?v=$id&t=10s',
      'https://youtu.be/$id?si=abc',
      'youtube.com/shorts/$id',
      ' https://m.youtube.com/live/$id ',
    ]) {
      expect(VideoLink.tryParse(link)!.youTubeId, id, reason: link);
      expect(VideoLink.tryParse(link)!.url, startsWith('https://'));
    }
    expect(VideoLink.tryParse('https://vimeo.com/1')!.youTubeId, isNull);
    for (final text in ['', 'hello', 'javascript:alert(1)', 'file:///etc/passwd']) {
      expect(VideoLink.tryParse(text), isNull, reason: text);
    }
  });

  test('GIVEN a photo with a place WHEN cleaning it THEN only the orientation is left', () {
    final exif = [
      ...'Exif'.codeUnits, 0, 0, //
      0x49, 0x49, 0x2A, 0, 8, 0, 0, 0, //
      2, 0, //
      0x12, 0x01, 3, 0, 1, 0, 0, 0, 6, 0, 0, 0, //
      0x25, 0x88, 4, 0, 1, 0, 0, 0, 38, 0, 0, 0, //
      0, 0, 0, 0, //
      ...'36.8065N'.codeUnits,
    ];
    final picture = [0xFF, 0xDB, 0, 4, 1, 2, 0xFF, 0xDA, 0, 3, 9, 1, 2, 3, 0xFF, 0xD9];
    final bytes = Uint8List.fromList(
      [0xFF, 0xD8, 0xFF, 0xE1, 0, exif.length + 2, ...exif, ...picture],
    );
    final cleaned = withoutMetadata(bytes);
    expect(String.fromCharCodes(cleaned), isNot(contains('36.8065')));
    expect(cleaned.sublist(cleaned.length - picture.length), picture);
    expect(cleaned.sublist(0, 4), [0xFF, 0xD8, 0xFF, 0xE1]);
    // Cleaning again finds the same orientation
    expect(withoutMetadata(cleaned), cleaned);
    expect(cleaned.length, 2 + 36 + picture.length);
  });

  group('news', () {
    final now = DateTime(2026, 12, 28, 10);
    GameTable table({
      String id = 't',
      String hostId = 'blake',
      Map<String, TablePlayerStatus> players = const {},
      DateTime? startsAt,
      bool isCancelled = false,
      TableVisibility visibility = TableVisibility.open,
      String location = 'Tunis',
      List<TableOption> options = const [],
    }) =>
        GameTable(
          id: id,
          communityId: 'c',
          communityName: 'TNDice',
          hostId: hostId,
          gameId: null,
          gameName: 'Eclipse',
          startsAt: startsAt ?? DateTime(2027, 1, 2, 16),
          location: location,
          notes: '',
          seats: 4,
          visibility: visibility,
          isCancelled: isCancelled,
          players: [
            for (final player in players.entries)
              TablePlayer(
                user: CommunityUser(id: player.key, username: player.key),
                status: player.value,
              ),
          ],
          options: options,
        );
    CommunityState state({
      List<GameTable> tables = const [],
      Map<String, String> requests = const {},
      Map<String, String> sentRequests = const {},
      Map<String, String> friends = const {},
      Map<String, String> invites = const {},
    }) =>
        CommunityState(
          userId: 'me',
          tables: {for (final table in tables) table.id: table},
          requests: requests,
          sentRequests: sentRequests,
          friends: friends,
          invites: invites,
        );
    List<String> titles(CommunityState? before, CommunityState after) =>
        findNews(before, after, now).news.map((item) => item.title).toList();
    const joined = TablePlayerStatus.joined;
    const invited = TablePlayerStatus.invited;

    test('GIVEN the first check WHEN there are invitations THEN only they are news', () {
      final first = state(
        tables: [
          table(players: {'blake': joined, 'me': invited}),
          table(id: 'other', players: {'blake': joined}),
        ],
        requests: {'casey': 'casey'},
        friends: {'blake': 'blake'},
        invites: {'c2': 'Sunday, blake'},
      );
      expect(titles(null, first), [
        'Friend request',
        'Invitation to a community',
        'blake invites you to play',
      ]);
      expect(titles(first, first), isEmpty);
      // It survives being stored
      expect(titles(CommunityState.fromJson(first.toJson()), first), isEmpty);
    });

    test('GIVEN my seat WHEN the table changes THEN it is news', () {
      final before = state(tables: [
        table(players: {'blake': joined, 'me': joined}),
      ]);
      List<String> after(GameTable table) => titles(before, state(tables: [table]));
      const players = {'blake': joined, 'me': joined};
      expect(after(table(players: players, isCancelled: true)), ['Table cancelled']);
      expect(after(table(players: players, location: 'Sousse')), ['Table changed']);
      expect(after(table(players: {'blake': joined})), ['You are not at this table anymore']);
      expect(after(table(players: {...players, 'casey': joined})), isEmpty);
      expect(
        after(table(players: {'blake': joined, 'me': TablePlayerStatus.declined})),
        isEmpty,
      );
      expect(
        titles(
          state(tables: [
            table(players: {'blake': joined, 'me': TablePlayerStatus.waiting}),
          ]),
          state(tables: [table(players: players)]),
        ),
        ['A seat is free, you are in'],
      );
    });

    test('GIVEN my own table WHEN guests answer THEN it is news, but not what I do', () {
      final before = state(tables: [
        table(hostId: 'me', players: {'me': joined, 'blake': invited}),
      ]);
      expect(
        titles(
          before,
          state(tables: [
            table(hostId: 'me', players: {'me': joined, 'blake': joined, 'casey': invited}),
          ]),
        ),
        ['blake takes part'],
      );
      expect(
        titles(
          before,
          state(tables: [
            table(hostId: 'me', location: 'Sfax', isCancelled: true, players: {'me': joined}),
          ]),
        ),
        isEmpty,
      );
    });

    test('GIVEN a vote WHEN it starts and ends THEN the right people know', () {
      List<TableOption> options([List<String> voters = const []]) => [
            TableOption.date(DateTime(2027, 1, 2, 16), id: 'd1'),
            TableOption.date(
              DateTime(2027, 1, 9, 16),
              id: 'd2',
              voters: [for (final voter in voters) CommunityUser(id: voter, username: voter)],
            ),
          ];
      const guests = {'blake': joined, 'me': joined};
      List<String> started(Map<String, TablePlayerStatus> players, TableVisibility visibility) =>
          titles(
            state(tables: [table(players: players, visibility: visibility)]),
            state(tables: [table(players: players, visibility: visibility, options: options())]),
          );
      expect(started(guests, TableVisibility.closed), ['Vote for the date of a table']);
      expect(started({'blake': joined}, TableVisibility.open), ['Vote for the date of a table']);
      expect(started({'blake': joined}, TableVisibility.closed), isEmpty);
      expect(
        started({'blake': joined, 'me': TablePlayerStatus.declined}, TableVisibility.open),
        isEmpty,
      );

      const players = {'me': joined, 'blake': joined, 'casey': invited};
      GameTable mine(List<String> voters) =>
          table(hostId: 'me', players: players, options: options(voters));
      expect(titles(state(tables: [mine([])]), state(tables: [mine(['blake'])])), isEmpty);
      final done = state(tables: [
        mine(['blake', 'casey']),
      ]);
      expect(
        titles(state(tables: [mine(['blake'])]), done),
        ['Everybody voted for the date'],
      );
      expect(titles(CommunityState.fromJson(done.toJson()), done), isEmpty);
    });

    test('GIVEN a vote WHEN somebody adds a game THEN the others know', () {
      List<TableOption> options([String? proposer]) => [
            const TableOption.game('Azul', id: 'g1'),
            if (proposer != null) TableOption.game('Root', id: 'g2', proposedBy: proposer),
          ];
      List<String> proposed(String proposer, String hostId) {
        GameTable tableWith(String? proposer) => table(
              hostId: hostId,
              players: const {'blake': joined, 'me': joined, 'casey': joined},
              options: options(proposer),
            );
        return titles(
          state(tables: [tableWith(null)]),
          state(tables: [tableWith(proposer)]),
        );
      }

      expect(proposed('casey', 'blake'), ['casey proposes: Root']);
      expect(proposed('casey', 'me'), ['casey proposes: Root']);
      expect(proposed('me', 'blake'), isEmpty);
    });

    test('GIVEN other tables and friends WHEN they are new THEN they are news', () {
      final before = state(sentRequests: {'blake': 'blake'});
      expect(
        titles(
          before,
          state(
            friends: {'blake': 'blake'},
            tables: [
              table(players: {'blake': joined}),
              table(id: 'closed', visibility: TableVisibility.closed),
              table(id: 'mine', hostId: 'me', players: {'me': joined}),
              table(id: 'over', startsAt: now.subtract(const Duration(hours: 2))),
            ],
          ),
        ),
        ['New friend', 'New table in TNDice'],
      );
    });

    test('GIVEN a table tomorrow WHEN checking twice THEN there is one reminder', () {
      final tomorrow = state(tables: [
        table(players: {'me': joined}, startsAt: now.add(const Duration(hours: 20))),
      ]);
      final result = findNews(tomorrow, tomorrow, now);
      expect(result.news.single.title, 'You play soon');
      expect(findNews(result.state, tomorrow, now).news, isEmpty);
    });

    test('GIVEN another account WHEN checking THEN nothing is compared', () {
      const other = CommunityState(userId: 'other');
      expect(titles(other, state(tables: [table()])), isEmpty);
    });
  });
}
