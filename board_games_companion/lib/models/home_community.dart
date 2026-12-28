import 'package:flutter/foundation.dart';

/// The community that the app opens with. Null for the user's own collections.
///
/// Saved in the preferences.
final ValueNotifier<String?> homeCommunityId = ValueNotifier(null);
