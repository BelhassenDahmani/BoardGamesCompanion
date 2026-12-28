import 'dart:math';

import 'package:flutter/material.dart';

import '../../common/app_colors.dart';
import '../../common/app_theme.dart';
import '../../common/dimensions.dart';
import '../../models/community/community_models.dart';
import '../../widgets/board_games/games_sliver.dart';

/// A table seen from above with its chairs. A chair fills up when somebody takes the seat.
class SeatsView extends StatelessWidget {
  const SeatsView({
    required this.seats,
    required this.players,
    required this.gameId,
    required this.imageUrl,
    required this.size,
    this.hostId,
    this.myId,
    this.hasNames = false,
    this.onFreeSeatTap,
    super.key,
  });

  static const double _maxChairSize = 52;
  static const double _nameHeight = 16;

  final int seats;

  /// Those who have a seat, each of them fills a chair.
  final List<CommunityUser> players;
  final String gameId;
  final String? imageUrl;
  final Size size;
  final String? hostId;
  final String? myId;
  final bool hasNames;
  final VoidCallback? onFreeSeatTap;

  @override
  Widget build(BuildContext context) {
    final numberOfChairs = max(seats, players.length);
    final nameHeight =
        hasNames ? MediaQuery.textScalerOf(context).scale(_nameHeight).ceilToDouble() : 0.0;
    final chairSize = _chairSizeFor(numberOfChairs, nameHeight);
    final radiusX = (size.width - chairSize) / 2;
    final radiusY = (size.height - chairSize - nameHeight) / 2;
    final center = Offset(size.width / 2, (size.height - nameHeight) / 2);
    final gap = chairSize * 0.12;
    final tableSize = Size(
      max(0, 2 * radiusX - chairSize - 2 * gap),
      max(0, 2 * radiusY - chairSize - 2 * gap - nameHeight),
    );
    // The host comes first, at the top of the table
    final sortedPlayers = [
      ...players.where((player) => player.id == hostId),
      ...players.where((player) => player.id != hostId),
    ];
    final nameWidth = chairSize * 1.7;

    return SizedBox.fromSize(
      size: size,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned.fromRect(
            rect: Rect.fromCenter(
              // Names hang below the chairs, so the free space isn't in the middle
              center: center.translate(0, nameHeight / 2),
              width: tableSize.width,
              height: tableSize.height,
            ),
            child: _Table(gameId: gameId, imageUrl: imageUrl),
          ),
          for (final (index, angle) in _angles(numberOfChairs, radiusX, radiusY).indexed)
            Positioned(
              left: center.dx + radiusX * cos(angle) - (hasNames ? nameWidth : chairSize) / 2,
              top: center.dy + radiusY * sin(angle) - chairSize / 2,
              width: hasNames ? nameWidth : chairSize,
              child: _seat(
                index < sortedPlayers.length ? sortedPlayers[index] : null,
                angle,
                chairSize,
                nameHeight,
              ),
            ),
        ],
      ),
    );
  }

  Widget _seat(CommunityUser? player, double angle, double chairSize, double nameHeight) {
    final chair = _Chair(
      size: chairSize,
      // The back of the chair points away from the table
      angle: angle + pi / 2,
      player: player,
      isHost: player != null && player.id == hostId,
      isMe: player != null && player.id == myId,
    );
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: player == null ? onFreeSeatTap : null,
      child: !hasNames
          ? chair
          : Column(
              children: [
                chair,
                SizedBox(
                  height: nameHeight,
                  child: Text(
                    player?.username ?? '',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTheme.theme.textTheme.titleSmall?.copyWith(
                      color: player?.id == myId
                          ? AppColors.accentColorLight
                          : AppColors.secondaryTextColor,
                    ),
                  ),
                ),
              ],
            ),
    );
  }

  /// As large as possible without touching the next chair.
  double _chairSizeFor(int numberOfChairs, double nameHeight) {
    final biggest = min(_maxChairSize, size.shortestSide * 0.26);
    final radiusX = (size.width - biggest) / 2;
    final radiusY = (size.height - biggest - nameHeight) / 2;
    // Ramanujan's estimate of the way around an ellipse
    final circumference = pi *
        (3 * (radiusX + radiusY) - sqrt((3 * radiusX + radiusY) * (radiusX + 3 * radiusY)));
    return min(biggest, circumference / max(1, numberOfChairs) * 0.85);
  }

  /// Spreads the chairs evenly along the ellipse, starting at the top.
  static List<double> _angles(int count, double radiusX, double radiusY) {
    const steps = 720;
    final distances = <double>[0];
    double angleOf(int step) => -pi / 2 + 2 * pi * step / steps;
    for (var step = 1; step <= steps; step++) {
      final dx = radiusX * (cos(angleOf(step)) - cos(angleOf(step - 1)));
      final dy = radiusY * (sin(angleOf(step)) - sin(angleOf(step - 1)));
      distances.add(distances.last + sqrt(dx * dx + dy * dy));
    }

    var step = 0;
    return [
      for (var chair = 0; chair < count; chair++)
        () {
          while (distances[step] < distances.last * chair / count) {
            step++;
          }
          return angleOf(step);
        }(),
    ];
  }
}

class _Table extends StatelessWidget {
  const _Table({required this.gameId, required this.imageUrl});

  final String gameId;
  final String? imageUrl;

  @override
  Widget build(BuildContext context) => DecoratedBox(
        decoration: BoxDecoration(
          gradient: const RadialGradient(
            radius: 0.9,
            colors: [AppColors.accentColorDark, AppColors.primaryColorLight],
          ),
          borderRadius: BorderRadius.circular(1000),
          border: Border.all(color: AppColors.accentColorDark, width: 2),
          boxShadow: const [
            BoxShadow(color: AppColors.shadowColor, blurRadius: Dimensions.standardSpacing),
          ],
        ),
        child: LayoutBuilder(
          builder: (_, constraints) => Center(
            child: ClipOval(
              child: GamePhoto(
                id: gameId,
                imageUrl: imageUrl,
                size: constraints.biggest.shortestSide * 0.72,
              ),
            ),
          ),
        ),
      );
}

class _Chair extends StatelessWidget {
  const _Chair({
    required this.size,
    required this.angle,
    required this.player,
    required this.isHost,
    required this.isMe,
  });

  static const Duration _duration = Duration(milliseconds: 500);

  final double size;
  final double angle;
  final CommunityUser? player;
  final bool isHost;
  final bool isMe;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: player == null ? 0 : 1),
        duration: _duration,
        curve: Curves.easeOutBack,
        builder: (_, taken, child) => CustomPaint(
          size: Size.square(size),
          painter: _ChairPainter(angle: angle, taken: taken.clamp(0, 1), isMe: isMe),
          child: SizedBox.square(
            dimension: size,
            child: Transform.scale(scale: taken, child: child),
          ),
        ),
        child: player == null
            ? null
            : Stack(
                alignment: Alignment.center,
                children: [
                  Text(
                    player!.username.substring(0, 1).toUpperCase(),
                    textScaler: TextScaler.noScaling,
                    style: TextStyle(
                      color: AppColors.onAccentColor,
                      fontSize: size * 0.4,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  if (isHost)
                    Positioned(
                      right: 0,
                      bottom: 0,
                      child: Icon(
                        Icons.star,
                        size: size * 0.36,
                        color: AppColors.whiteColor,
                        shadows: const [Shadow(blurRadius: 3)],
                      ),
                    ),
                ],
              ),
      );
}

class _ChairPainter extends CustomPainter {
  const _ChairPainter({required this.angle, required this.taken, required this.isMe});

  final double angle;

  /// From 0 for a free chair to 1 for a taken one.
  final double taken;
  final bool isMe;

  @override
  void paint(Canvas canvas, Size size) {
    final side = size.width;
    final seat = RRect.fromRectAndRadius(
      Rect.fromCenter(center: Offset(0, side * 0.06), width: side * 0.72, height: side * 0.7),
      Radius.circular(side * 0.2),
    );
    final back = RRect.fromRectAndRadius(
      Rect.fromCenter(center: Offset(0, -side * 0.38), width: side * 0.84, height: side * 0.17),
      Radius.circular(side * 0.085),
    );
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = max(1, side * 0.04)
      ..color = Color.lerp(
        AppColors.secondaryTextColor,
        isMe ? AppColors.whiteColor : AppColors.accentColorLight,
        taken,
      )!;
    canvas
      ..save()
      ..translate(side / 2, side / 2)
      ..rotate(angle)
      ..drawRRect(
        back,
        Paint()..color = Color.lerp(AppColors.lineColor, AppColors.accentColorDark, taken)!,
      )
      ..drawRRect(back, line)
      ..drawRRect(
        seat,
        Paint()..color = Color.lerp(AppColors.primaryColorLight, AppColors.accentColor, taken)!,
      )
      ..drawRRect(seat, line)
      ..restore();
  }

  @override
  bool shouldRepaint(_ChairPainter oldDelegate) =>
      oldDelegate.angle != angle || oldDelegate.taken != taken || oldDelegate.isMe != isMe;
}
