import 'dart:math';

import 'package:flutter/material.dart';
import 'package:numberpicker/numberpicker.dart';
import 'package:sprintf/sprintf.dart';

import '../../common/app_colors.dart';
import '../../common/app_text.dart';
import '../../common/app_theme.dart';
import '../../common/dimensions.dart';

String formatPlayDuration(Duration duration) {
  final minutes = duration.inMinutes % Duration.minutesPerHour;
  return duration.inHours == 0
      ? sprintf(AppText.playDurationMinutesFormat, [minutes])
      : sprintf(AppText.playDurationHoursFormat, [duration.inHours, minutes]);
}

/// Returns null when the user changes nothing.
Future<Duration?> pickDuration(BuildContext context, Duration duration) => showDialog<Duration>(
      context: context,
      builder: (_) => _DurationDialog(duration: duration),
    );

class _DurationDialog extends StatefulWidget {
  const _DurationDialog({required this.duration});

  final Duration duration;

  @override
  State<_DurationDialog> createState() => _DurationDialogState();
}

class _DurationDialogState extends State<_DurationDialog> {
  static const int _maxHours = 99;
  static const double _itemWidth = 56;

  late int _hours = widget.duration.inHours.clamp(0, _maxHours);
  late int _minutes = max(0, widget.duration.inMinutes) % Duration.minutesPerHour;

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: const Text(AppText.playthroughsLogDurationSectionTitle),
        content: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          mainAxisSize: MainAxisSize.min,
          children: [
            _picker(_hours, _maxHours, (hours) => _hours = hours),
            Text('h', style: AppTheme.theme.textTheme.bodyMedium),
            const SizedBox(width: Dimensions.standardSpacing),
            _picker(
              _minutes,
              Duration.minutesPerHour - 1,
              (minutes) => _minutes = minutes,
              isLoop: true,
            ),
            Text('min', style: AppTheme.theme.textTheme.bodyMedium),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text(AppText.cancel, style: TextStyle(color: AppColors.accentColor)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, Duration(hours: _hours, minutes: _minutes)),
            child: const Text(AppText.ok, style: TextStyle(color: AppColors.accentColor)),
          ),
        ],
      );

  Widget _picker(int value, int maxValue, ValueChanged<int> onChanged, {bool isLoop = false}) =>
      NumberPicker(
        value: value,
        minValue: 0,
        maxValue: maxValue,
        infiniteLoop: isLoop,
        itemWidth: _itemWidth,
        selectedTextStyle: const TextStyle(
          color: AppColors.accentColor,
          fontSize: Dimensions.doubleExtraLargeFontSize,
        ),
        onChanged: (newValue) => setState(() => onChanged(newValue)),
      );
}
