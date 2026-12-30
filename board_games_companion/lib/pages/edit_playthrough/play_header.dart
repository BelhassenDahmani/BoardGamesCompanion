import 'dart:async';
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter_mobx/flutter_mobx.dart';

import '../../common/app_colors.dart';
import '../../common/app_icons.dart';
import '../../common/app_text.dart';
import '../../common/app_theme.dart';
import '../../common/dimensions.dart';
import '../../widgets/common/app_icon.dart';
import '../../widgets/common/elevated_icon_button.dart';
import '../../widgets/playthrough/calendar_card.dart';
import '../../widgets/playthrough/duration_dialog.dart';
import 'edit_playthrough_view_model.dart';

/// The top of a play: its date next to the title and the clock.
class PlayHeader extends StatelessWidget implements PreferredSizeWidget {
  const PlayHeader({
    required this.viewModel,
    required this.actions,
    required this.onPickDate,
    super.key,
  });

  static const double _clockBarHeight = 60;
  static const double _dateWidth = 80;

  final EditPlaythoughViewModel viewModel;
  final List<Widget> actions;
  final VoidCallback onPickDate;

  @override
  Size get preferredSize => const Size.fromHeight(kToolbarHeight + _clockBarHeight);

  @override
  Widget build(BuildContext context) => Stack(
        children: [
          AppBar(
            automaticallyImplyLeading: false,
            centerTitle: true,
            leadingWidth: _dateWidth,
            leading: const SizedBox.shrink(),
            title: const FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(AppText.editPlaythroughPageTitle),
            ),
            actions: actions,
            bottom: PreferredSize(
              preferredSize: const Size.fromHeight(_clockBarHeight),
              child: SizedBox(
                height: _clockBarHeight,
                child: Padding(
                  padding: const EdgeInsets.only(
                    left: _dateWidth,
                    right: Dimensions.standardSpacing,
                  ),
                  child: PlayClock(viewModel: viewModel),
                ),
              ),
            ),
          ),
          // Over both bars
          Positioned(
            left: Dimensions.standardSpacing,
            top: MediaQuery.paddingOf(context).top + Dimensions.standardSpacing,
            bottom: Dimensions.standardSpacing,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Observer(
                builder: (_) => CalendarCard(
                  viewModel.playthroughStartTime,
                  onTap: viewModel.playthoughEnded ? onPickDate : null,
                ),
              ),
            ),
          ),
        ],
      );
}

/// Counts the seconds of a running play and can be paused. Shows how long a finished play took.
class PlayClock extends StatefulWidget {
  const PlayClock({required this.viewModel, super.key});

  final EditPlaythoughViewModel viewModel;

  static String format(Duration duration) {
    String twoDigits(int value) => value.toString().padLeft(2, '0');
    return [
      duration.inHours.toString(),
      twoDigits(duration.inMinutes % Duration.minutesPerHour),
      twoDigits(duration.inSeconds % Duration.secondsPerMinute),
    ].join(':');
  }

  @override
  State<PlayClock> createState() => _PlayClockState();
}

class _PlayClockState extends State<PlayClock> {
  static const double _fontSize = 28;

  late final Timer _timer;

  EditPlaythoughViewModel get _viewModel => widget.viewModel;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!_viewModel.playthoughEnded && !_viewModel.isPaused) {
        setState(() {});
      }
    });
  }

  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Observer(
        builder: (context) {
          final hasEnded = _viewModel.playthoughEnded;
          final isPaused = _viewModel.isPaused;
          final duration = _viewModel.durationAt(DateTime.now());
          return Row(
            children: [
              Expanded(
                child: InkWell(
                  onTap: hasEnded ? () => _changeDuration(context, duration) : null,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          isPaused
                              ? AppText.playPaused
                              : AppText.editPlaythroughDurationHeaderTitle,
                          style: AppTheme.theme.textTheme.titleMedium?.copyWith(
                            color: isPaused ? AppColors.redColor : null,
                          ),
                        ),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          spacing: Dimensions.standardSpacing,
                          children: [
                            Text(
                              hasEnded ? formatPlayDuration(duration) : PlayClock.format(duration),
                              style: TextStyle(
                                fontFamily: AppTheme.fontFamily,
                                fontSize: _fontSize,
                                height: 1.1,
                                fontWeight: FontWeight.bold,
                                color:
                                    isPaused ? AppColors.secondaryTextColor : AppColors.accentColor,
                                // Digits of the same width don't make the clock tremble
                                fontFeatures: const [FontFeature.tabularFigures()],
                              ),
                            ),
                            if (hasEnded)
                              const AppIcon(AppIcons.edit, color: AppColors.secondaryTextColor),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              if (!hasEnded)
                ElevatedIconButton(
                  title: isPaused ? AppText.playResume : AppText.playPause,
                  icon: AppIcon(
                    isPaused ? AppIcons.resume : AppIcons.pause,
                    color: AppColors.onAccentColor,
                  ),
                  color: isPaused ? AppColors.greenColor : AppColors.accentColor,
                  onPressed: () => _viewModel.togglePause(),
                ),
            ],
          );
        },
      );

  Future<void> _changeDuration(BuildContext context, Duration duration) async {
    final newDuration = await pickDuration(context, duration);
    if (newDuration != null) {
      _viewModel.updateDuration(
        newDuration.inHours,
        newDuration.inMinutes % Duration.minutesPerHour,
      );
    }
  }
}
