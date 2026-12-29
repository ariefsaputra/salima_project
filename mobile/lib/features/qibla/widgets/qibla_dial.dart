import 'dart:math';

import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../data/qibla_direction.dart';

/// Piringan kompas. Sisi atasnya adalah arah HP menghadap.
class QiblaDial extends StatefulWidget {
  const QiblaDial({
    super.key,
    required this.heading,
    required this.bearing,
    this.isFacing = false,
  });

  /// Arah HP dari utara sejati.
  final double heading;

  /// Arah kiblat dari utara sejati. Null jika jarum belum boleh tampil.
  final double? bearing;

  final bool isFacing;

  @override
  State<QiblaDial> createState() => _QiblaDialState();
}

class _QiblaDialState extends State<QiblaDial> {
  /// Tidak dibatasi 0-360, agar piringan tidak berputar balik saat melewati
  /// utara.
  late double _heading = widget.heading;

  @override
  void didUpdateWidget(QiblaDial oldWidget) {
    super.didUpdateWidget(oldWidget);
    _heading += turnBetween(_heading, widget.heading);
  }

  @override
  Widget build(BuildContext context) {
    return AspectRatio(
      aspectRatio: 1,
      child: TweenAnimationBuilder<double>(
        tween: Tween(end: _heading),
        duration: const Duration(milliseconds: 150),
        builder: (_, heading, _) => CustomPaint(
          painter: _DialPainter(
            heading: heading,
            bearing: widget.bearing,
            isFacing: widget.isFacing,
          ),
        ),
      ),
    );
  }
}

class _DialPainter extends CustomPainter {
  const _DialPainter({
    required this.heading,
    required this.bearing,
    required this.isFacing,
  });

  final double heading;
  final double? bearing;
  final bool isFacing;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final kaabaSize = size.width * 0.12;
    final radius = size.width / 2 - kaabaSize * 1.3;

    canvas.drawCircle(center, radius, Paint()..color = AppColors.surface);
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = isFacing ? 4 : 2
        ..color = isFacing ? AppColors.success : AppColors.sage,
    );

    for (var degrees = 0; degrees < 360; degrees += 6) {
      final isMajor = degrees % 30 == 0;
      final direction = _direction(degrees - heading);
      canvas.drawLine(
        center + direction * (radius - 8),
        center + direction * (radius - (isMajor ? 18 : 13)),
        Paint()
          ..strokeWidth = isMajor ? 2 : 1
          ..color = isMajor ? AppColors.forestGreen : AppColors.sage,
      );
    }

    for (final (index, label) in ['U', 'T', 'S', 'B'].indexed) {
      final text = TextPainter(
        text: TextSpan(
          text: label,
          style: TextStyle(
            fontFamily: AppTypography.bodyFont,
            fontSize: size.width * 0.055,
            fontWeight: FontWeight.w600,
            color: index == 0 ? AppColors.error : AppColors.textPrimary,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      final at =
          center +
          _direction(index * 90 - heading) * (radius - size.width * 0.1);
      text.paint(canvas, at - text.size.center(Offset.zero));
      text.dispose();
    }

    // Tanda tetap untuk arah HP menghadap.
    canvas.drawLine(
      center - Offset(0, radius + 5),
      center - Offset(0, radius - 9),
      Paint()
        ..strokeWidth = 5
        ..strokeCap = StrokeCap.round
        ..color = AppColors.warning,
    );

    final bearing = this.bearing;
    if (bearing == null) return;
    _paintNeedle(canvas, center, bearing - heading, radius);
    _paintKaaba(
      canvas,
      center + _direction(bearing - heading) * (radius + kaabaSize * 0.75),
      kaabaSize,
    );
  }

  void _paintNeedle(Canvas canvas, Offset center, double angle, double radius) {
    canvas
      ..save()
      ..translate(center.dx, center.dy)
      ..rotate(angle * pi / 180);

    final length = radius * 0.66;
    final width = radius * 0.14;
    Path half(double side) => Path()
      ..moveTo(0, -length)
      ..lineTo(side * width, 0)
      ..lineTo(0, 0)
      ..close();
    canvas
      ..drawPath(half(-1), Paint()..color = AppColors.success)
      ..drawPath(half(1), Paint()..color = AppColors.forestGreen)
      ..drawCircle(Offset.zero, width, Paint()..color = AppColors.forestGreen)
      ..drawCircle(Offset.zero, width * 0.6, Paint()..color = AppColors.surface)
      ..restore();
  }

  /// Ka'bah tetap tegak di mana pun letaknya.
  void _paintKaaba(Canvas canvas, Offset center, double size) {
    final w = size * 0.42;
    final slope = size * 0.18;
    final h = size * 0.5;
    final top = center.dy - h / 2;
    Offset at(double x, double y) => Offset(center.dx + x * w, top + y);

    void fill(List<Offset> points, Color color) => canvas.drawPath(
      Path()..addPolygon(points, true),
      Paint()..color = color,
    );

    fill([
      at(0, -slope),
      at(1, 0),
      at(0, slope),
      at(-1, 0),
    ], const Color(0xFF4A4A46));
    for (final (side, color) in [
      (-1.0, const Color(0xFF1B1B19)),
      (1.0, const Color(0xFF30302D)),
    ]) {
      fill([at(side, 0), at(0, slope), at(0, slope + h), at(side, h)], color);
      fill([
        at(side, h * 0.2),
        at(0, slope + h * 0.2),
        at(0, slope + h * 0.38),
        at(side, h * 0.38),
      ], AppColors.warning);
    }
  }

  static Offset _direction(double degrees) {
    final radians = degrees * pi / 180;
    return Offset(sin(radians), -cos(radians));
  }

  @override
  bool shouldRepaint(_DialPainter old) =>
      old.heading != heading ||
      old.bearing != bearing ||
      old.isFacing != isFacing;
}
