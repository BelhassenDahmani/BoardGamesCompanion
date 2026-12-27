import 'dart:math';

import 'package:board_games_companion/utilities/finger_picker.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final random = Random(1);
  final fingers = [11, 12, 13, 14, 15];

  Map<int, int> pick(FingerPickerMode mode, int count, {List<int>? from}) =>
      pickFingers(from ?? fingers, mode: mode, count: count, random: random);

  group('GIVEN fingers on the screen ', () {
    test('WHEN picking winners THEN somebody is always left out', () {
      expect(pick(FingerPickerMode.winners, 2).length, 2);
      expect(pick(FingerPickerMode.winners, 4, from: [1, 2]).length, 1);
    });

    test('WHEN picking teams THEN they are even', () {
      final teams = pick(FingerPickerMode.teams, 2).values.toList()..sort();
      expect(teams, [1, 1, 1, 2, 2]);
    });

    test('WHEN picking an order THEN everyone gets their own turn', () {
      final result = pick(FingerPickerMode.order, 1);
      expect(result.keys.toSet(), fingers.toSet());
      expect(result.values.toList()..sort(), [1, 2, 3, 4, 5]);
    });

    test('WHEN picking many times THEN everyone has the same chance', () {
      final wins = {for (final finger in fingers) finger: 0};
      for (var i = 0; i < 5000; i++) {
        final winner = pick(FingerPickerMode.winners, 1).keys.single;
        wins[winner] = wins[winner]! + 1;
      }
      expect(wins.values.every((count) => count > 850 && count < 1150), isTrue);
    });
  });
}
