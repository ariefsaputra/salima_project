import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Lentera menyala di depan lengkung berhias, untuk sisi kiri kartu salat.
class LanternArt extends StatelessWidget {
  const LanternArt({super.key, this.ambient = kAlwaysCompleteAnimation});

  /// Dari 0 sampai 1. Cahaya dan ayunannya mereda menuju 1, lalu diam.
  final Animation<double> ambient;

  static const _gold = Color(0xFFD0A34C);
  static const _green = Color(0xFF1F5D4C);
  static const _greenLight = Color(0xFF4E927B);

  /// Lenteranya saja, dengan gantungan di (47, 18) dan dasar di y = 101.
  /// [flicker] dari -1 sampai 1.
  static void paintLantern(Canvas canvas, double flicker) {
    const light = Offset(47, 72);
    final glow = 40 + 5 * flicker;
    canvas.drawCircle(
      light,
      glow,
      Paint()
        ..shader = RadialGradient(
          colors: [
            Color.fromRGBO(255, 190, 70, 0.55 + 0.12 * flicker),
            const Color(0x00FFBE46),
          ],
        ).createShader(Rect.fromCircle(center: light, radius: glow)),
    );

    final gold = Paint()..color = _gold;
    Paint across(Rect rect, Color from, Color to) =>
        Paint()..shader = LinearGradient(colors: [from, to]).createShader(rect);

    // Gantungan dan kubah.
    canvas.drawCircle(
      const Offset(47, 21),
      3,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4
        ..color = _gold,
    );
    canvas.drawRect(const Rect.fromLTRB(46.2, 24, 47.8, 31), gold);
    final dome = Path()
      ..moveTo(27, 52)
      ..cubicTo(26, 40, 41, 40, 47, 29)
      ..cubicTo(53, 40, 68, 40, 67, 52)
      ..close();
    canvas.drawPath(dome, across(dome.getBounds(), _greenLight, _green));

    // Kaca dengan cahaya di dalamnya.
    const glass = Rect.fromLTRB(29, 54, 65, 92);
    canvas.drawRect(
      glass,
      Paint()
        ..shader = RadialGradient(
          radius: 0.75,
          colors: [
            const Color(0xFFFFF6CF),
            Color.lerp(
              const Color(0xFFF7B43F),
              const Color(0xFFFFD27A),
              0.5 + 0.5 * flicker,
            )!,
            const Color(0xFFC9812A),
          ],
        ).createShader(glass),
    );

    // Tiang dan lengkung jendela.
    final pillar = Paint()..color = _green;
    for (final x in [29.0, 41.0, 53.0, 65.0]) {
      canvas.drawRect(Rect.fromLTRB(x - 1.3, 53, x + 1.3, 92), pillar);
    }
    for (final x in [35.0, 47.0, 59.0]) {
      canvas.drawPath(
        Path()
          ..moveTo(x - 6, 54)
          ..lineTo(x + 6, 54)
          ..lineTo(x + 6, 64)
          ..quadraticBezierTo(x + 5, 58, x, 56)
          ..quadraticBezierTo(x - 5, 58, x - 6, 64)
          ..close(),
        pillar,
      );
    }

    for (final (left, top, right, bottom) in const [
      (25.0, 50.0, 69.0, 54.0),
      (25.0, 91.0, 69.0, 95.0),
      (29.0, 95.0, 65.0, 101.0),
    ]) {
      final rect = Rect.fromLTRB(left, top, right, bottom);
      canvas.drawRRect(
        RRect.fromRectAndRadius(rect, const Radius.circular(1.2)),
        across(rect, _greenLight, _green),
      );
    }
    canvas.drawRect(const Rect.fromLTRB(25, 53, 69, 54.2), gold);
    canvas.drawRect(const Rect.fromLTRB(25, 91, 69, 92.2), gold);
  }

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: RepaintBoundary(
      child: CustomPaint(
        painter: _LanternPainter(ambient),
        size: Size.infinite,
      ),
    ),
  );
}

class _LanternPainter extends CustomPainter {
  _LanternPainter(this.ambient) : super(repaint: ambient);

  final Animation<double> ambient;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.clipRect(Offset.zero & size);

    // Digambar pada bidang 90 x 110, rata tengah dan bawah.
    final scale = math.max(size.width / 90, size.height / 110);
    canvas.translate((size.width - 90 * scale) / 2, size.height - 110 * scale);
    canvas.scale(scale);

    _arch(canvas);

    final calming = 1 - Curves.easeIn.transform(ambient.value);
    final time = ambient.value * 2 * math.pi;
    final flicker =
        (math.sin(time * 7) * 0.6 + math.sin(time * 17) * 0.4) * calming;

    canvas.save();
    canvas.translate(47, 18);
    canvas.rotate(math.sin(time * 4) * 0.045 * calming);
    canvas.translate(-47, -18);
    LanternArt.paintLantern(canvas, flicker);
    canvas.restore();
    canvas.restore();
  }

  void _arch(Canvas canvas) {
    final outside = Path()
      ..moveTo(0, 0)
      ..lineTo(84, 0)
      ..cubicTo(74, 12, 60, 8, 52, 20)
      ..cubicTo(44, 32, 30, 28, 24, 44)
      ..cubicTo(19, 58, 8, 62, 7, 80)
      ..lineTo(7, 110)
      ..lineTo(0, 110)
      ..close();
    canvas.drawPath(outside, Paint()..color = const Color(0xFFDDE7D6));

    // Bintang segi delapan berulang di dalam lengkung.
    canvas.save();
    canvas.clipPath(outside);
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.9
      ..color = const Color(0xFFB4CBB4);
    for (var row = 0; row < 8; row++) {
      for (var column = 0; column < 7; column++) {
        canvas.save();
        canvas.translate(column * 15.0, row * 15.0);
        final square = Rect.fromCircle(center: Offset.zero, radius: 5.4);
        canvas.drawRect(square, line);
        canvas.rotate(math.pi / 4);
        canvas.drawRect(square, line);
        canvas.restore();
      }
    }
    canvas.restore();

    canvas.drawPath(
      outside,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.4
        ..color = LanternArt._gold.withValues(alpha: 0.75),
    );
  }

  @override
  bool shouldRepaint(_LanternPainter old) => old.ambient != ambient;
}
