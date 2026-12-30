import 'package:flutter/foundation.dart';

/// How long the clock of a running play stood still.
@immutable
class PlayPause {
  const PlayPause({this.total = Duration.zero, this.since});

  factory PlayPause.fromJson(Map<String, dynamic> json) => PlayPause(
        total: Duration(milliseconds: json['total'] as int? ?? 0),
        since: DateTime.tryParse(json['since'] as String? ?? ''),
      );

  /// All the pauses that are over.
  final Duration total;

  /// When the current pause started, null while playing.
  final DateTime? since;

  bool get isPaused => since != null;

  PlayPause toggledAt(DateTime now) => since == null
      ? PlayPause(total: total, since: now)
      : PlayPause(total: total + now.difference(since!));

  Duration playtime(DateTime start, DateTime now) {
    final playtime = (since ?? now).difference(start) - total;
    return playtime.isNegative ? Duration.zero : playtime;
  }

  Map<String, dynamic> toJson() => {
        'total': total.inMilliseconds,
        'since': since?.toUtc().toIso8601String(),
      };
}
