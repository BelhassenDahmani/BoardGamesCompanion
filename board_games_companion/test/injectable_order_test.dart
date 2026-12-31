import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// The file is changed by hand. A part that needs a later one keeps the whole app from starting,
/// and no other test would notice.
void main() {
  test('GIVEN the parts of the app WHEN starting THEN each one finds what it needs', () {
    // Registered in main.dart
    final known = {'ScreenshotController'};
    final source = File('lib/injectable.config.dart').readAsStringSync();
    final registrations =
        RegExp(r'gh\.(singleton|factory)\w*<_i\d+\.(\w+)>\(').allMatches(source).toList();
    expect(registrations.length, greaterThan(40));
    for (final (index, registration) in registrations.indexed) {
      final end = index + 1 < registrations.length
          ? registrations[index + 1].start
          : source.length;
      if (registration[1] == 'singleton') {
        final needed = RegExp(r'gh<_i\d+\.(\w+)>\(')
            .allMatches(source.substring(registration.start, end))
            .map((match) => match[1]);
        for (final part in needed) {
          expect(known, contains(part), reason: '${registration[2]} is created before $part');
        }
      }
      known.add(registration[2]!);
    }
  });
}
