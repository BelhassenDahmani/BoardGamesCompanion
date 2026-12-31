import 'dart:math';

import 'package:flutter/material.dart';

import '../../common/app_colors.dart';
import '../../common/app_styles.dart';
import '../../common/app_theme.dart';
import '../../models/community/community_models.dart';
import '../../models/hive/player.dart';
import '../../widgets/board_games/games_sliver.dart';
import '../../widgets/player/player_image.dart';
import 'champion_widgets.dart';
import 'community_widgets.dart';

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
    this.championId,
    this.hasNames = false,
    this.playersWithPhoto = const {},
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

  /// The one to beat has a crown on the chair.
  final String? championId;
  final bool hasNames;

  /// Photos on this phone, by the id of the player.
  final Map<String, Player> playersWithPhoto;
  final VoidCallback? onFreeSeatTap;

  @override
  Widget build(BuildContext context) {
    final numberOfChairs = max(seats, players.length);
    final nameHeight =
        hasNames ? MediaQuery.textScalerOf(context).scale(_nameHeight).ceilToDouble() : 0.0;
    final chairSize = _chairSizeFor(numberOfChairs, nameHeight);
    final radiusX = (size.width - chairSize) / 2;
    final radiusY = (size.height - chairSize) / 2 - nameHeight;
    final center = size.center(Offset.zero);
    final gap = chairSize * 0.12;
    final tableSize = Size(
      max(0, 2 * radiusX - chairSize - 2 * gap),
      max(0, 2 * radiusY - chairSize - 2 * gap),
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
              center: center,
              width: tableSize.width,
              height: tableSize.height,
            ),
            child: _Table(gameId: gameId, imageUrl: imageUrl),
          ),
          for (final (index, angle) in _angles(numberOfChairs, radiusX, radiusY).indexed)
            Positioned(
              left: center.dx + radiusX * cos(angle) - (hasNames ? nameWidth : chairSize) / 2,
              top: center.dy +
                  radiusY * sin(angle) -
                  chairSize / 2 -
                  (_isNameAbove(angle) ? nameHeight : 0),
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

  /// Names are on the outside, where the table doesn't hide them.
  bool _isNameAbove(double angle) => sin(angle) < -0.1;

  Widget _seat(CommunityUser? player, double angle, double chairSize, double nameHeight) {
    final chair = _Chair(
      size: chairSize,
      // The back of the chair points away from the table
      angle: angle + pi / 2,
      isTaken: player != null,
      isMe: player != null && player.id == myId,
      isChampion: player != null && player.id == championId,
      photo: _photoOf(player, chairSize * _Chair.photoRatio),
    );
    final name = SizedBox(
      height: nameHeight,
      child: Text(
        [
          if (player != null && player.id == hostId) '★',
          player?.name ?? '',
        ].join(' '),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: AppTheme.theme.textTheme.titleSmall?.copyWith(
          color: player?.id == myId ? AppColors.accentColor : AppColors.secondaryTextColor,
        ),
      ),
    );
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: player == null ? onFreeSeatTap : null,
      child: !hasNames
          ? chair
          : Column(children: _isNameAbove(angle) ? [name, chair] : [chair, name]),
    );
  }

  Widget? _photoOf(CommunityUser? player, double size) {
    final playerWithPhoto = playersWithPhoto[player?.id];
    return playerWithPhoto != null
        ? ClipOval(
            child: SizedBox.square(
              dimension: size,
              child: PlayerImage(
                player: playerWithPhoto,
                avatarImageSize: Size.square(size),
              ),
            ),
          )
        : player != null && hasPhoto(player)
            ? CommunityUserAvatar(user: player, size: size)
            : null;
  }

  /// As large as possible without touching the next chair.
  double _chairSizeFor(int numberOfChairs, double nameHeight) {
    final biggest = min(_maxChairSize, size.shortestSide * 0.26);
    final radiusX = (size.width - biggest) / 2;
    final radiusY = (size.height - biggest) / 2 - nameHeight;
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

  static const double _edgeRatio = 0.035;

  final String gameId;
  final String? imageUrl;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
        builder: (_, constraints) {
          final height = constraints.biggest.shortestSide;
          return DecoratedBox(
            // The edge is gold
            decoration: _decorationOf(
              const [AppColors.accentColorLight, _shadedAccent, AppColors.accentColor],
            ),
            child: Padding(
              padding: EdgeInsets.all(max(2, height * _edgeRatio)),
              child: DecoratedBox(
                decoration: _decorationOf(
                  const [AppColors.tableColorLight, AppColors.tableColor],
                ),
                child: Center(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(AppStyles.defaultCornerRadius),
                    child: GamePhoto(id: gameId, imageUrl: imageUrl, size: height * 0.6),
                  ),
                ),
              ),
            ),
          );
        },
      );

  BoxDecoration _decorationOf(List<Color> colors) => BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: colors,
        ),
        borderRadius: BorderRadius.circular(1000),
      );
}

/// Between the accent color and its dark variant, for the shine of the gold.
const Color _shadedAccent = Color(0xFFB98F3C);

class _Chair extends StatelessWidget {
  const _Chair({
    required this.size,
    required this.angle,
    required this.isTaken,
    required this.isMe,
    required this.isChampion,
    this.photo,
  });

  static const double _crownRatio = 0.34;
  static const double photoRatio = 0.62;
  static const Duration _duration = Duration(milliseconds: 500);

  final double size;
  final double angle;
  final bool isTaken;
  final bool isMe;
  final bool isChampion;
  final Widget? photo;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: isTaken ? 1 : 0),
        duration: _duration,
        curve: Curves.easeOut,
        builder: (_, taken, __) => CustomPaint(
          size: Size.square(size),
          painter: _ChairPainter(angle: angle, taken: taken, isMe: isMe),
          child: isChampion
              ? SizedBox.square(
                  dimension: size,
                  child: Center(
                    child: CrownIcon(
                      size: size * _crownRatio,
                      color: isMe ? AppColors.onAccentColor : AppColors.accentColorLight,
                    ),
                  ),
                )
              : photo == null
                  ? null
                  : SizedBox.square(
                      dimension: size,
                      child: Center(child: Opacity(opacity: taken, child: photo)),
                    ),
        ),
      );
}

/// Free chairs are metal, taken ones are black with a gold edge and the one of the user is gold.
class _ChairPainter extends CustomPainter {
  const _ChairPainter({required this.angle, required this.taken, required this.isMe});

  static const double _freeOpacity = 0.6;

  final double angle;

  /// From 0 for a free chair to 1 for a taken one.
  final double taken;
  final bool isMe;

  @override
  void paint(Canvas canvas, Size size) {
    final side = size.width;
    final seat = Rect.fromCenter(
      center: Offset(0, side * 0.07),
      width: side * 0.72,
      height: side * 0.7,
    );
    final back = Rect.fromCenter(
      center: Offset(0, -side * 0.38),
      width: side * 0.84,
      height: side * 0.18,
    );
    final opacity = _freeOpacity + (1 - _freeOpacity) * taken;
    Color blend(Color free, Color ofOthers, Color mine) =>
        Color.lerp(free, isMe ? mine : ofOthers, taken)!.withValues(alpha: opacity);

    final seatPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          blend(
            AppColors.metalColorLight,
            AppColors.tableColorLight,
            AppColors.accentColorLight,
          ),
          blend(AppColors.metalColor, AppColors.tableColor, _shadedAccent),
        ],
      ).createShader(seat);
    final backPaint = Paint()
      ..color = blend(AppColors.metalColor, AppColors.accentColor, AppColors.accentColorLight);
    final edgePaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = max(1, side * 0.045)
      ..color = blend(
        AppColors.metalColorDark,
        AppColors.accentColor,
        AppColors.accentColorDark,
      );
    final roundSeat = RRect.fromRectAndRadius(seat, Radius.circular(side * 0.2));
    final roundBack = RRect.fromRectAndRadius(back, Radius.circular(side * 0.09));

    canvas
      ..save()
      ..translate(side / 2, side / 2)
      ..rotate(angle)
      ..drawRRect(roundSeat, seatPaint)
      ..drawRRect(roundSeat, edgePaint)
      ..drawRRect(roundBack, backPaint)
      ..drawRRect(roundBack, edgePaint)
      ..restore();
  }

  @override
  bool shouldRepaint(_ChairPainter oldDelegate) =>
      oldDelegate.angle != angle || oldDelegate.taken != taken || oldDelegate.isMe != isMe;
}
