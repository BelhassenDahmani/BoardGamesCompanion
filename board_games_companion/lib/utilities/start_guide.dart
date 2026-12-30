import '../services/bgg_token_service.dart';
import '../stores/board_games_store.dart';
import '../stores/community_store.dart';

/// What a new user has to do before the app gets interesting.
///
/// It has no state of its own, needs to be read from within an Observer.
class StartGuide {
  const StartGuide(this._communityStore, this._tokenService, this._boardGamesStore);

  final CommunityStore _communityStore;
  final BggTokenService _tokenService;
  final BoardGamesStore _boardGamesStore;

  /// Others can only invite those who have a username.
  bool get hasAccount => _communityStore.isSignedIn && _communityStore.me != null;

  String? get username => _communityStore.me?.username;

  /// Whoever is signed in gets the benefit of the doubt until the communities are loaded.
  bool get hasCommunity =>
      _communityStore.isSignedIn &&
      (!_communityStore.isLoaded || _communityStore.communities.isNotEmpty);

  /// The token usually comes from a community.
  bool get hasBgg => _tokenService.hasToken;

  /// Before joining a community there is no point in looking for a token.
  bool get lacksBgg => hasCommunity && !hasBgg;

  bool get hasGames => _boardGamesStore.allBoardGames.any((game) => game.isInAnyCollection);

  /// Whoever has games already knows the way.
  bool get isNeeded => !hasGames;
}
