enum GamesTab {
  owned,
  friends,
  wishlist,

  /// Not a collection, but who is the best at each game.
  crowns,
}

extension ToGamesTab on int {
  GamesTab toCollectionsTab() => GamesTab.values.elementAtOrNull(this) ?? GamesTab.owned;
}
