import 'dart:math';

enum FingerPickerMode { winners, teams, order }

/// Draws lots between the fingers on the screen.
///
/// Returns a number for every finger that was picked:
///  * [FingerPickerMode.winners] always 1, fingers that weren't picked are left out
///  * [FingerPickerMode.teams] the number of the team, teams differ by one player at most
///  * [FingerPickerMode.order] the turn, starting from 1
Map<int, int> pickFingers(
  Iterable<int> fingers, {
  required FingerPickerMode mode,
  required int count,
  required Random random,
}) {
  final shuffledFingers = fingers.toList()..shuffle(random);
  return switch (mode) {
    FingerPickerMode.winners => {
        // Somebody has to lose, otherwise there is nothing to pick
        for (final finger in shuffledFingers.take(min(count, max(1, shuffledFingers.length - 1))))
          finger: 1,
      },
    FingerPickerMode.teams => {
        for (var index = 0; index < shuffledFingers.length; index++)
          shuffledFingers[index]: index % count + 1,
      },
    FingerPickerMode.order => {
        for (var index = 0; index < shuffledFingers.length; index++)
          shuffledFingers[index]: index + 1,
      },
  };
}
