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
import 'bgg_token_service.dart';
import 'environment_service.dart';

@singleton
class BoardGamesSearchService {
  BoardGamesSearchService(this._environmentService, this._tokenService) {
    _httpClient = RetryClient(http.Client());
  }

  final EnvironmentService _environmentService;
  final BggTokenService _tokenService;

  static const String _bggHost = 'boardgamegeek.com';

  /// The most games that BGG describes in a single request
  static const int _maxNumberOfResults = 20;

  /// An arbitrary number of seconds to wait until a request should timeout
  final Duration _searchTimeout = const Duration(seconds: 10);

  late RetryClient _httpClient;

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
    final ids = sortBggSearchResults(searchDocument, searchPhrase).take(_maxNumberOfResults);
    if (ids.isEmpty) {
      return [];
    }

    return parseBggGames(await _getFromBgg('xmlapi2/thing', {'id': ids.join(','), 'stats': '1'}));
  }

  Future<XmlDocument> _getFromBgg(String path, Map<String, String> queryParameters) async {
    final response = await _httpClient
        .get(Uri.https(_bggHost, path, queryParameters), headers: _tokenService.headers)
        .timeout(_searchTimeout);
    if (response.statusCode != HttpStatus.ok) {
      throw HttpException('BGG search failed with ${response.statusCode}');
    }

    return XmlDocument.parse(response.body);
  }
}

/// Ids of the found games. Names equal to the [searchPhrase] go first, followed by the ones that
/// start with it.
@visibleForTesting
List<String> sortBggSearchResults(XmlDocument document, String searchPhrase) {
  final phrase = searchPhrase.trim().toLowerCase();
  int rank(String name) => name == phrase
      ? 0
      : name.startsWith(phrase)
          ? 1
          : 2;

  final ranks = <String, int>{};
  for (final item in document.rootElement.findElements('item')) {
    final id = item.getAttribute('id');
    final name = item.getElement('name')?.getAttribute('value')?.toLowerCase();
    if (id != null && name != null) {
      // The same game is listed under each of its names and types
      ranks[id] = min(ranks[id] ?? 2, rank(name));
    }
  }

  return [
    for (var wantedRank = 0; wantedRank <= 2; wantedRank++)
      ...ranks.entries.where((entry) => entry.value == wantedRank).map((entry) => entry.key),
  ];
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
    ));
  }

  return games;
}
