import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:sprintf/sprintf.dart';

import '../../common/app_colors.dart';
import '../../common/app_icons.dart';
import '../../common/app_text.dart';
import '../../common/app_theme.dart';
import '../../common/dimensions.dart';
import '../../models/hive/player.dart';
import '../../utilities/finger_picker.dart';
import '../../widgets/player_statistics/play_stats_filter_bar.dart';
import '../../widgets/player_statistics/player_statistics_row.dart';

/// Everyone puts a finger on the screen and the app draws lots.
class FingerPickerPage extends StatefulWidget {
  const FingerPickerPage({
    this.players = const [],
    this.random,
    super.key,
  });

  static const String pageRoute = '/fingerPicker';

  /// How long the fingers have to stay before the lots are drawn.
  static const Duration holdDuration = Duration(milliseconds: 2500);

  /// The players of a play. One finger is drawn, and the page pops with the player it belongs to.
  final List<Player> players;

  final Random? random;

  @override
  State<FingerPickerPage> createState() => _FingerPickerPageState();
}

class _FingerPickerPageState extends State<FingerPickerPage> with SingleTickerProviderStateMixin {
  static const int _maxCount = 4;

  late final Random _random = widget.random ?? Random.secure();
  late final AnimationController _pulseController = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 800),
  )..repeat(reverse: true);

  FingerPickerMode _mode = FingerPickerMode.winners;
  int _count = 1;

  /// Positions of the fingers on the screen by the id of the pointer.
  final Map<int, Offset> _fingers = {};
  final Map<int, Color> _colors = {};
  Map<int, int>? _result;
  Timer? _timer;

  int get _minNumberOfFingers => _mode == FingerPickerMode.teams ? max(2, _count) : 2;

  @override
  void dispose() {
    _timer?.cancel();
    _pulseController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          title: Text(AppText.fingerPickerTitle, style: AppTheme.titleTextStyle),
        ),
        body: SafeArea(
          child: Column(
            children: [
              if (widget.players.isEmpty)
                Padding(
                  padding: const EdgeInsets.all(Dimensions.standardSpacing),
                  child: Wrap(
                    spacing: Dimensions.standardSpacing,
                    runSpacing: Dimensions.standardSpacing,
                    children: [
                      _countMenu(
                        mode: FingerPickerMode.winners,
                        format: AppText.fingerPickerWinnersFormat,
                        firstCount: 1,
                      ),
                      _countMenu(
                        mode: FingerPickerMode.teams,
                        format: AppText.fingerPickerTeamsFormat,
                        firstCount: 2,
                      ),
                      InkWell(
                        onTap: () => _setMode(FingerPickerMode.order, 1),
                        child: StatsFilterChip(
                          label: AppText.fingerPickerOrder,
                          isActive: _mode == FingerPickerMode.order,
                          icon: AppIcons.order,
                        ),
                      ),
                    ],
                  ),
                ),
              Expanded(
                child: Listener(
                  behavior: HitTestBehavior.opaque,
                  onPointerDown: (event) => _addFinger(event),
                  onPointerMove: (event) => _moveFinger(event),
                  onPointerUp: (event) => _removeFinger(event),
                  onPointerCancel: (event) => _removeFinger(event),
                  child: Stack(
                    children: [
                      if (_result == null)
                        Center(
                          child: Text(
                            _fingers.length < _minNumberOfFingers
                                ? AppText.fingerPickerInstructions
                                : AppText.fingerPickerHold,
                            style: AppTheme.theme.textTheme.displaySmall,
                          ),
                        ),
                      Positioned.fill(
                        child: AnimatedBuilder(
                          animation: _pulseController,
                          builder: (_, __) => CustomPaint(
                            painter: _FingersPainter(
                              fingers: Map.of(_fingers),
                              colors: _colors,
                              result: _result,
                              isNumbered: _mode != FingerPickerMode.winners,
                              pulse: _pulseController.value,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              // The fingers have no names
              if (widget.players.isNotEmpty)
                // Its place is kept, otherwise it would cover the finger that was drawn
                Visibility(
                  visible: _result != null,
                  maintainSize: true,
                  maintainAnimation: true,
                  maintainState: true,
                  child: _winner(),
                ),
            ],
          ),
        ),
      );

  Widget _winner() => ColoredBox(
        color: AppColors.primaryColorExtraLight,
        child: Padding(
          padding: const EdgeInsets.all(Dimensions.doubleStandardSpacing),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                AppText.fingerPickerWho,
                textAlign: TextAlign.center,
                style: AppTheme.theme.textTheme.displaySmall,
              ),
              const SizedBox(height: Dimensions.standardSpacing),
              Wrap(
                alignment: WrapAlignment.center,
                spacing: Dimensions.standardSpacing,
                runSpacing: Dimensions.standardSpacing,
                children: [
                  for (final player in widget.players)
                    InkWell(
                      onTap: () => Navigator.pop(context, player),
                      child: Padding(
                        padding: const EdgeInsets.all(Dimensions.halfStandardSpacing),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            PlayerStatisticsAvatar(player: player),
                            const SizedBox(height: Dimensions.halfStandardSpacing),
                            Text(player.name ?? '', style: AppTheme.theme.textTheme.bodyLarge),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
      );

  Widget _countMenu({
    required FingerPickerMode mode,
    required String format,
    required int firstCount,
  }) =>
      StatsFilterMenu<int>(
        value: _mode == mode ? _count : firstCount,
        label: sprintf(format, [if (_mode == mode) _count else firstCount]),
        isActive: _mode == mode,
        options: {
          for (var count = firstCount; count <= _maxCount; count++) count: sprintf(format, [count]),
        },
        onSelected: (count) => _setMode(mode, count),
      );

  void _setMode(FingerPickerMode mode, int count) => setState(() {
        _mode = mode;
        _count = count;
        _reset();
      });

  void _addFinger(PointerDownEvent event) => setState(() {
        if (_result != null) {
          // The result stays on the screen until someone starts another round
          _reset();
        }

        final usedColors = _colors.values.toSet();
        _fingers[event.pointer] = event.localPosition;
        _colors[event.pointer] = AppColors.chartColorPallete.firstWhere(
          (color) => !usedColors.contains(color),
          orElse: () => AppColors.accentColor,
        );
        _restartTimer();
      });

  void _moveFinger(PointerMoveEvent event) {
    if (_result == null && _fingers.containsKey(event.pointer)) {
      setState(() => _fingers[event.pointer] = event.localPosition);
    }
  }

  void _removeFinger(PointerEvent event) {
    if (_result == null) {
      setState(() {
        _fingers.remove(event.pointer);
        _colors.remove(event.pointer);
        _restartTimer();
      });
    }
  }

  void _reset() {
    _timer?.cancel();
    _fingers.clear();
    _colors.clear();
    _result = null;
  }

  void _restartTimer() {
    _timer?.cancel();
    if (_fingers.length >= _minNumberOfFingers) {
      _timer = Timer(FingerPickerPage.holdDuration, () => _pick());
    }
  }

  void _pick() {
    unawaited(HapticFeedback.heavyImpact());
    setState(() {
      final result = pickFingers(_fingers.keys, mode: _mode, count: _count, random: _random);
      _result = result;
      if (_mode == FingerPickerMode.teams) {
        for (final entry in result.entries) {
          _colors[entry.key] = AppColors.chartColorPallete[entry.value - 1];
        }
      }
    });
  }
}

class _FingersPainter extends CustomPainter {
  _FingersPainter({
    required this.fingers,
    required this.colors,
    required this.result,
    required this.isNumbered,
    required this.pulse,
  });

  static const double _radius = 56;
  static const double _ringWidth = 6;

  final Map<int, Offset> fingers;
  final Map<int, Color> colors;
  final Map<int, int>? result;
  final bool isNumbered;
  final double pulse;

  @override
  void paint(Canvas canvas, Size size) {
    for (final finger in fingers.entries) {
      final color = colors[finger.key] ?? AppColors.accentColor;
      final number = result?[finger.key];
      if (result != null && number == null) {
        // Not picked
        canvas.drawCircle(finger.value, _radius / 3, Paint()..color = color.withAlpha(60));
        continue;
      }

      final radius = _radius + pulse * (result == null ? 6 : 14);
      canvas
        ..drawCircle(finger.value, _radius - 14, Paint()..color = color)
        ..drawCircle(
          finger.value,
          radius,
          Paint()
            ..color = color
            ..style = PaintingStyle.stroke
            ..strokeWidth = _ringWidth,
        );
      if (number != null && isNumbered) {
        // Above the ring, a finger hides what is underneath it
        final isNearTop = finger.value.dy < _radius + 80;
        _paintNumber(
          canvas,
          '$number',
          finger.value + Offset(0, isNearTop ? _radius + 44 : -_radius - 44),
          color,
        );
      }
    }
  }

  void _paintNumber(Canvas canvas, String number, Offset center, Color color) {
    final textPainter = TextPainter(
      text: TextSpan(
        text: number,
        style: TextStyle(
          fontFamily: AppTheme.fontFamily,
          fontSize: 44,
          fontWeight: FontWeight.bold,
          color: color,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    textPainter.paint(canvas, center - Offset(textPainter.width / 2, textPainter.height / 2));
  }

  @override
  bool shouldRepaint(_FingersPainter oldDelegate) => true;
}
