import 'package:flutter/foundation.dart';

/// How the lists of games look.
enum GamesLayout { photos, smallPhotos, list }

/// Shared by every list of games, so that the choice is made only once. Saved in the preferences.
final ValueNotifier<GamesLayout> gamesLayout = ValueNotifier(GamesLayout.photos);
