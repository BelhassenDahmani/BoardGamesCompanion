import 'package:flutter/foundation.dart';

/// Expansions belong to their base games, so they are only listed when the user wants to.
enum ExpansionsVisibility { hidden, shown, only }

/// Stays as it is until the app is closed.
final ValueNotifier<ExpansionsVisibility> expansionsVisibility =
    ValueNotifier(ExpansionsVisibility.hidden);
