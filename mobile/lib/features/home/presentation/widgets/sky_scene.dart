import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';

/// Suasana langit di kepala Beranda, menurut jam HP.
enum SkyPhase {
  /// Matahari terbit dan terbenam.
  golden([Color(0xFF1C5D4C), Color(0xFF9DB083), Color(0xFFFBD48C)]),
  day([Color(0xFF1C6652), Color(0xFF56A08C), Color(0xFFD3E8D2)]),
  night([Color(0xFF0B2F2B), Color(0xFF15473F), Color(0xFF2F6F5B)]);

  const SkyPhase(this.colors);

  /// Dari atas ke bawah.
  final List<Color> colors;

  static SkyPhase at(int hour) => switch (hour) {
    >= 5 && < 8 || >= 16 && < 18 => golden,
    >= 8 && < 16 => day,
    _ => night,
  };
}

/// Langit beserta awan, matahari, atau bintang yang bergerak pelan.
class SkyScene extends StatelessWidget {
  const SkyScene({super.key, required this.phase, required this.ambient});

  final SkyPhase phase;

  /// Dari 0 sampai 1. Gerakannya mereda menuju 1, lalu diam.
  final Animation<double> ambient;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: RepaintBoundary(
      child: CustomPaint(
        painter: _SkyPainter(phase, ambient),
        size: Size.infinite,
      ),
    ),
  );
}

class _SkyPainter extends CustomPainter {
  _SkyPainter(this.phase, this.ambient) : super(repaint: ambient);

  final SkyPhase phase;
  final Animation<double> ambient;

  /// Letak (x, y) terhadap ukuran langit, jari-jari, dan awal kedipnya.
  static const _stars = [
    (0.47, 0.20, 1.1, 0.0),
    (0.55, 0.34, 1.6, 1.3),
    (0.61, 0.13, 1.2, 2.1),
    (0.67, 0.27, 0.9, 3.4),
    (0.73, 0.10, 1.7, 0.7),
    (0.88, 0.38, 1.0, 4.4),
    (0.96, 0.12, 1.4, 2.8),
    (0.52, 0.50, 1.0, 5.2),
    (0.61, 0.46, 1.2, 1.9),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.drawRect(
      rect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: phase.colors,
          stops: const [0, 0.4, 0.72],
        ).createShader(rect),
    );

    switch (phase) {
      case SkyPhase.golden:
        _sun(canvas, Offset(size.width * 0.70, size.height * 0.33), 13);
        _clouds(canvas, size, const Color(0xFFFFE9BE));
      case SkyPhase.day:
        _sun(canvas, Offset(size.width * 0.75, size.height * 0.19), 14);
        _clouds(canvas, size, Colors.white);
      case SkyPhase.night:
        _starsAndMoon(canvas, size);
    }
  }

  /// Sisa gerakan: penuh di awal, nol saat [ambient] selesai.
  double get _calming => 1 - Curves.easeIn.transform(ambient.value);

  double _wave(double cycles, [double shift = 0]) =>
      math.sin(ambient.value * cycles * 2 * math.pi + shift) * _calming;

  void _sun(Canvas canvas, Offset centre, double radius) {
    final glow = radius * (4.6 + 0.5 * _wave(3));
    canvas.drawCircle(
      centre,
      glow,
      Paint()
        ..shader = const RadialGradient(
          colors: [Color(0x99FFF1C4), Color(0x00FFF1C4)],
        ).createShader(Rect.fromCircle(center: centre, radius: glow)),
    );
    canvas.drawCircle(centre, radius, Paint()..color = const Color(0xFFFFF3CF));
  }

  void _clouds(Canvas canvas, Size size, Color color) {
    final drift = Curves.easeOut.transform(ambient.value);

    for (final (x, y, scale, speed, alpha) in const [
      (0.63, 0.12, 0.9, 34.0, 0.50),
      (0.90, 0.24, 0.7, 20.0, 0.38),
      (0.60, 0.48, 0.6, 30.0, 0.30),
    ]) {
      canvas.save();
      canvas.translate(size.width * x + speed * (drift - 0.5), size.height * y);
      canvas.scale(scale);
      canvas.drawPath(
        Path()
          ..moveTo(-34, 6)
          ..quadraticBezierTo(-26, -3, -14, -1)
          ..quadraticBezierTo(-6, -13, 7, -6)
          ..quadraticBezierTo(18, -10, 23, 0)
          ..quadraticBezierTo(34, 0, 40, 6)
          ..close(),
        Paint()..color = color.withValues(alpha: alpha),
      );
      canvas.restore();
    }
  }

  void _starsAndMoon(Canvas canvas, Size size) {
    for (final (x, y, radius, shift) in _stars) {
      final light = 0.72 + 0.28 * _wave(5, shift);
      canvas.drawCircle(
        Offset(size.width * x, size.height * y),
        radius * (0.8 + 0.2 * light),
        Paint()..color = Colors.white.withValues(alpha: light),
      );
    }

    final moon = Offset(size.width * 0.66, size.height * 0.40);
    final glow = 40.0 + 4 * _wave(3);
    canvas.drawCircle(
      moon,
      glow,
      Paint()
        ..shader = RadialGradient(
          colors: [
            AppColors.softGold.withValues(alpha: 0.35),
            AppColors.softGold.withValues(alpha: 0),
          ],
        ).createShader(Rect.fromCircle(center: moon, radius: glow)),
    );
    canvas.drawPath(
      Path.combine(
        PathOperation.difference,
        Path()..addOval(Rect.fromCircle(center: moon, radius: 12)),
        Path()
          ..addOval(Rect.fromCircle(center: moon.translate(6, -4), radius: 10)),
      ),
      Paint()..color = const Color(0xFFFBEFC8),
    );
  }

  @override
  bool shouldRepaint(_SkyPainter old) =>
      old.phase != phase || old.ambient != ambient;
}
