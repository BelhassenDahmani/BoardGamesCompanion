import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_mobx/flutter_mobx.dart';
import 'package:sprintf/sprintf.dart';

import '../../common/app_colors.dart';
import '../../common/app_icons.dart';
import '../../common/app_text.dart';
import '../../common/app_theme.dart';
import '../../common/dimensions.dart';
import '../../pages/community/community_page.dart';
import '../../pages/settings/settings_page.dart';
import '../../utilities/start_guide.dart';
import '../common/app_icon.dart';
import '../common/send_username_button.dart';
import '../player_statistics/player_statistics_row.dart';
import '../player_statistics/statistics_card.dart';

/// Makes its child glow, so that it's the first thing to be seen.
class Pulse extends StatefulWidget {
  const Pulse({required this.builder, super.key});

  /// Gets a value that goes from 0 to 1 and back.
  final Widget Function(double value) builder;

  @override
  State<Pulse> createState() => _PulseState();
}

class _PulseState extends State<Pulse> with SingleTickerProviderStateMixin {
  late final _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: _controller,
        builder: (_, __) => widget.builder(Curves.easeInOut.transform(_controller.value)),
      );
}

/// The menu button with a ring around it.
class StartHereMenuButton extends StatelessWidget {
  const StartHereMenuButton({super.key});

  @override
  Widget build(BuildContext context) => Pulse(
        builder: (value) => Padding(
          padding: const EdgeInsets.all(Dimensions.halfStandardSpacing),
          child: DecoratedBox(
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(
                color: AppColors.accentColor.withValues(alpha: 0.4 + 0.6 * value),
                width: 2,
              ),
            ),
            child: IconButton(
              tooltip: AppText.startHereMenu,
              padding: EdgeInsets.zero,
              icon: const AppIcon(AppIcons.menu, color: AppColors.accentColor),
              onPressed: () => Scaffold.of(context).openDrawer(),
            ),
          ),
        ),
      );
}

/// An arrow to the menu, and the steps to follow.
class StartHere extends StatelessWidget {
  const StartHere({required this.guide, super.key});

  static const double _arrowWidth = 84;
  static const double _arrowHeight = 84;

  final StartGuide guide;

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InkWell(
            onTap: () => Scaffold.of(context).openDrawer(),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Pulse(
                  builder: (value) => Transform.translate(
                    offset: Offset(0, 6 * (1 - value)),
                    child: const CustomPaint(
                      size: Size(_arrowWidth, _arrowHeight),
                      painter: _ArrowPainter(),
                    ),
                  ),
                ),
                const SizedBox(width: Dimensions.standardSpacing),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        AppText.startHere.toUpperCase(),
                        style: AppTheme.titleTextStyle.copyWith(
                          color: AppColors.accentColor,
                          fontSize: Dimensions.doubleExtraLargeFontSize,
                        ),
                      ),
                      Text(
                        AppText.startHereHint,
                        style: AppTheme.theme.textTheme.bodyLarge,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Observer(
            builder: (context) => StatisticsCard(
              title: AppText.startSteps,
              children: [
                _step(
                  context,
                  title: AppText.startAccountTitle,
                  description: AppText.startAccount,
                  icon: AppIcons.thatIsMe,
                  isDone: guide.hasAccount,
                  pageRoute: CommunityPage.pageRoute,
                ),
                _step(
                  context,
                  title: AppText.startCommunityTitle,
                  description: guide.username == null
                      ? AppText.startCommunityNoAccount
                      : '${sprintf(AppText.startCommunityFormat, [guide.username])}'
                          '\n\n${AppText.startCommunityOther}',
                  icon: AppIcons.community,
                  isDone: guide.hasCommunity,
                  pageRoute: CommunityPage.pageRoute,
                ),
                if (guide.username != null && !guide.hasCommunity)
                  SendUsernameButton(username: guide.username!),
                _step(
                  context,
                  title: guide.lacksBgg ? AppText.startBggNotSharedTitle : AppText.startBggTitle,
                  description: guide.lacksBgg
                      ? AppText.startBgg
                      : '${AppText.startBggLater}\n\n${AppText.startBggWhy}',
                  icon: AppIcons.online,
                  isDone: guide.hasBgg,
                  pageRoute: SettingsPage.pageRoute,
                ),
                if (!guide.hasBgg) const _WithoutKey(),
                _step(
                  context,
                  title: AppText.startGamesTitle,
                  description: guide.hasBgg ? AppText.startGames : AppText.startGamesLater,
                  icon: AppIcons.gameShelf,
                  isDone: guide.hasGames,
                  pageRoute: SettingsPage.pageRoute,
                ),
              ],
            ),
          ),
        ],
      );

  Widget _step(
    BuildContext context, {
    required String title,
    required String description,
    required IconData icon,
    required bool isDone,
    required String pageRoute,
  }) =>
      PlayerStatisticsRow(
        leading: AppIcon(
          isDone ? AppIcons.checked : icon,
          color: isDone ? AppColors.greenColor : AppColors.accentColor,
        ),
        title: title,
        subtitle: isDone ? null : description,
        onTap: () => Navigator.pushNamed(context, pageRoute),
      );
}

/// What has to wait for the key, for those who wonder why they need it.
class _WithoutKey extends StatelessWidget {
  const _WithoutKey();

  @override
  Widget build(BuildContext context) => Theme(
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          tilePadding: EdgeInsets.zero,
          expandedCrossAxisAlignment: CrossAxisAlignment.start,
          iconColor: AppColors.accentColor,
          collapsedIconColor: AppColors.accentColor,
          title: Text(
            AppText.startWithoutTitle,
            style: AppTheme.theme.textTheme.bodyLarge?.copyWith(color: AppColors.accentColor),
          ),
          children: [
            for (final line in AppText.settingsBggWhat)
              Padding(
                padding: const EdgeInsets.only(bottom: Dimensions.standardSpacing),
                child: Text('• $line', style: AppTheme.theme.textTheme.titleMedium),
              ),
          ],
        ),
      );
}

/// Starts at the text on the right and bends up to the menu in the corner.
class _ArrowPainter extends CustomPainter {
  const _ArrowPainter();

  static const double _strokeWidth = 4;
  static const double _headLength = 16;

  /// The middle of the menu button.
  static const double _tipX = 28;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = AppColors.accentColor
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..strokeWidth = _strokeWidth;
    const tip = Offset(_tipX, _strokeWidth);
    canvas
      ..drawPath(
        Path()
          ..moveTo(size.width, size.height - 24)
          ..quadraticBezierTo(_tipX, size.height - 20, tip.dx, tip.dy),
        paint,
      )
      ..drawPath(
        Path()
          ..moveTo(tip.dx - _headLength * sin(pi / 5), tip.dy + _headLength * cos(pi / 5))
          ..lineTo(tip.dx, tip.dy)
          ..lineTo(tip.dx + _headLength * sin(pi / 5), tip.dy + _headLength * cos(pi / 5)),
        paint,
      );
  }

  @override
  bool shouldRepaint(_ArrowPainter oldDelegate) => false;
}
