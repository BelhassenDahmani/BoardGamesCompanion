import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:http/retry.dart';
import 'package:injectable/injectable.dart';
import 'package:xml/xml.dart';

import '../models/api/board_game_type.dart';
import '../models/api/search/board_game_search_dto.dart';
import '../models/bgg/ranked_game.dart';
import 'bgg_token_service.dart';
import 'environment_service.dart';

class BggSearchException extends HttpException {
  const BggSearchException(this.statusCode) : super('BGG search failed with $statusCode');

  final int statusCode;
}

@singleton
class BoardGamesSearchService {
  BoardGamesSearchService(this._environmentService, this._tokenService) {
    _httpClient = RetryClient(http.Client());
  }

  final EnvironmentService _environmentService;
  final BggTokenService _tokenService;

  static const String _bggHost = 'boardgamegeek.com';

  /// The most games that BGG describes in a single request
  static const int maxNumberOfResults = 20;

  /// An arbitrary number of seconds to wait until a request should timeout
  final Duration _searchTimeout = const Duration(seconds: 10);

  late RetryClient _httpClient;

  /// BGG asks to slow down when there are many requests in a row.
  static const int _maxAttempts = 4;

  @visibleForTesting
  Duration pause = const Duration(milliseconds: 700);

  @visibleForTesting
  set webClient(http.Client client) => _httpClient = RetryClient(client);

  Future<List<BoardGameSearchResultDto>> search(String? searchPhrase) async {
    if (searchPhrase?.isEmpty ?? true) {
      return [];
    }

    // The search server belongs to the author of the original app, only their builds can use it
    if (_environmentService.searchBoardGamesApiBaseUrl.isEmpty) {
      return _searchBgg(searchPhrase!);
    }

    final url = '${_environmentService.searchBoardGamesApiBaseUrl}/api/search?query=$searchPhrase';
    final response = await _httpClient.get(
      Uri.parse(url),
      headers: <String, String>{
        'Ocp-Apim-Subscription-Key': _environmentService.searchBoardGamesApiSubscriptionKey,
      },
    ).timeout(_searchTimeout);

    final boardGamesMap = jsonDecode(response.body) as List<dynamic>;
    return boardGamesMap
        .map<BoardGameSearchResultDto>(
            (dynamic json) => BoardGameSearchResultDto.fromJson(json as Map<String, dynamic>))
        .toList();
  }

  Future<List<BoardGameSearchResultDto>> _searchBgg(String searchPhrase) async {
    final searchDocument = await _getFromBgg('xmlapi2/search', {
      'query': searchPhrase,
      'type': 'boardgame,boardgameexpansion',
    });
    final ids = sortBggSearchResults(searchDocument, searchPhrase).take(maxNumberOfResults);
    if (ids.isEmpty) {
      return [];
    }

    return parseBggGames(await _getFromBgg('xmlapi2/thing', {'id': ids.join(','), 'stats': '1'}));
  }

  /// Ids of the games on BGG with that name: 0 when it is the same, 1 when it only starts the
  /// same way and 2 for the other ones. Meant for many names in a row.
  Future<Map<String, int>> rankIds(
    String name, {
    required String Function(String name) simplify,
  }) async =>
      rankBggSearchResults(
        await _getPatiently('xmlapi2/search', {
          'query': name,
          'type': 'boardgame,boardgameexpansion',
        }),
        name,
        simplify,
      );

  Future<List<BoardGameSearchResultDto>> describe(List<String> ids) async => [
        for (var start = 0; start < ids.length; start += maxNumberOfResults)
          ...parseBggGames(await _getPatiently('xmlapi2/thing', {
            'id': ids.skip(start).take(maxNumberOfResults).join(','),
            'stats': '1',
          })),
      ];

  /// The current ranks of up to [maxNumberOfResults] games.
  Future<List<RankedGame>> ranked(List<String> ids) async => parseRankedGames(
        await _getPatiently('xmlapi2/thing', {'id': ids.join(','), 'stats': '1'}),
      );

  Future<XmlDocument> _getPatiently(String path, Map<String, String> queryParameters) async {
    for (var attempt = 1;; attempt++) {
      await Future<void>.delayed(pause * (attempt * attempt));
      try {
        return await _getFromBgg(path, queryParameters);
      } on BggSearchException catch (e) {
        final isBusy = e.statusCode == HttpStatus.tooManyRequests ||
            e.statusCode >= HttpStatus.internalServerError;
        if (!isBusy || attempt == _maxAttempts) {
          rethrow;
        }
      }
    }
  }

  Future<XmlDocument> _getFromBgg(String path, Map<String, String> queryParameters) async {
    final response = await _httpClient
        .get(Uri.https(_bggHost, path, queryParameters), headers: _tokenService.headers)
        .timeout(_searchTimeout);
    if (response.statusCode != HttpStatus.ok) {
      throw BggSearchException(response.statusCode);
    }

    return XmlDocument.parse(response.body);
  }
}

/// Ids of the found games. Names equal to the [searchPhrase] go first, followed by the ones that
/// start with it.
@visibleForTesting
List<String> sortBggSearchResults(XmlDocument document, String searchPhrase) {
  final ranks = rankBggSearchResults(
    document,
    searchPhrase,
    (name) => name.trim().toLowerCase(),
  );
  return [
    for (var wantedRank = 0; wantedRank <= 2; wantedRank++)
      ...ranks.entries.where((entry) => entry.value == wantedRank).map((entry) => entry.key),
  ];
}

/// How much the names of the found games are like the [searchPhrase], by their ids.
@visibleForTesting
Map<String, int> rankBggSearchResults(
  XmlDocument document,
  String searchPhrase,
  String Function(String name) simplify,
) {
  final phrase = simplify(searchPhrase);
  int rank(String name) => name == phrase
      ? 0
      : name.startsWith(phrase)
          ? 1
          : 2;

  final ranks = <String, int>{};
  for (final item in document.rootElement.findElements('item')) {
    final id = item.getAttribute('id');
    final name = item.getElement('name')?.getAttribute('value');
    if (id != null && name != null) {
      // The same game is listed under each of its names and types
      ranks[id] = min(ranks[id] ?? 2, rank(simplify(name)));
    }
  }

  return ranks;
}

@visibleForTesting
List<RankedGame> parseRankedGames(XmlDocument document) {
  final itemsById = {
    for (final item in document.rootElement.findElements('item')) item.getAttribute('id'): item,
  };
  // Zero means unknown on BGG
  int? known(int? value) => value == 0 ? null : value;
  return [
    for (final game in parseBggGames(document))
      RankedGame(
        id: game.id,
        name: game.name,
        thumbnailUrl: game.thumbnailUrl,
        imageUrl: game.imageUrl,
        year: known(game.yearPublished),
        rank: game.rank,
        rating: _average(itemsById[game.id], 'average'),
        weight: _average(itemsById[game.id], 'averageweight'),
        minPlayers: known(game.minNumberOfPlayers),
        maxPlayers: known(game.maxNumberOfPlayers),
        minMinutes: known(game.minPlaytimeInMinutes),
        maxMinutes: known(game.maxPlaytimeInMinutes),
        isCoop: itemsById[game.id]
            ?.findElements('link')
            .any((link) => link.getAttribute('value') == _coopMechanic),
      ),
  ];
}

const String _coopMechanic = 'Cooperative Game';

double? _average(XmlElement? item, String elementName) {
  final average = double.tryParse(
    item?.findAllElements(elementName).firstOrNull?.getAttribute('value') ?? '',
  );
  return average == 0 ? null : average;
}

@visibleForTesting
List<BoardGameSearchResultDto> parseBggGames(XmlDocument document) {
  final games = <BoardGameSearchResultDto>[];
  for (final item in document.rootElement.findElements('item')) {
    final id = item.getAttribute('id');
    final names = item.findElements('name');
    if (id == null || names.isEmpty) {
      continue;
    }

    final primaryName = names.firstWhere(
      (name) => name.getAttribute('type') == 'primary',
      orElse: () => names.first,
    );
    int? valueOf(String elementName) =>
        int.tryParse(item.getElement(elementName)?.getAttribute('value') ?? '');
    games.add(BoardGameSearchResultDto(
      id: id,
      name: primaryName.getAttribute('value') ?? '',
      type: item.getAttribute('type') == 'boardgameexpansion'
          ? BoardGameType.expansion
          : BoardGameType.boardGame,
      yearPublished: valueOf('yearpublished'),
      imageUrl: item.getElement('image')?.innerText.trim(),
      thumbnailUrl: item.getElement('thumbnail')?.innerText.trim(),
      minNumberOfPlayers: valueOf('minplayers'),
      maxNumberOfPlayers: valueOf('maxplayers'),
      minPlaytimeInMinutes: valueOf('minplaytime'),
      maxPlaytimeInMinutes: valueOf('maxplaytime'),
      rank: int.tryParse(
        item
                .findAllElements('rank')
                .where((rank) => rank.getAttribute('name') == 'boardgame')
                .firstOrNull
                ?.getAttribute('value') ??
            '',
      ),
    ));
  }

  return games;
}
