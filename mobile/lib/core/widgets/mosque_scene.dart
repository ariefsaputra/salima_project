import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/app_colors.dart';

/// Ilustrasi masjid dengan kubah, menara, dan taman.
///
/// Digambar dengan kode, bukan file gambar, supaya tajam di semua ukuran layar.
class MosqueScene extends StatelessWidget {
  const MosqueScene({
    super.key,
    this.alignment = 0.5,
    this.scale = 1,
    this.showGarden = true,
    this.showWaves = false,
  });

  /// Warna taman paling depan, untuk menyambung gambar ke bawah.
  static const gardenFront = Color(0xFF3C7558);

  /// Titik tengah kubah pada lebar gambar, dari 0 (kiri) sampai 1 (kanan).
  final double alignment;

  /// Besar masjid terhadap tinggi gambar.
  final double scale;
  final bool showGarden;

  /// Gelombang hijau di tepi bawah.
  final bool showWaves;

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: RepaintBoundary(
        child: CustomPaint(
          painter: _MosquePainter(alignment, scale, showGarden, showWaves),
          size: Size.infinite,
        ),
      ),
    );
  }
}

class _MosquePainter extends CustomPainter {
  const _MosquePainter(
    this.alignment,
    this.scale,
    this.showGarden,
    this.showWaves,
  );

  final double alignment;
  final double scale;
  final bool showGarden;
  final bool showWaves;

  static const _wallLight = Color(0xFFFBF3E2);
  static const _wallShade = Color(0xFFDCCFB4);
  static const _domeLight = Color(0xFF8CC4AC);
  static const _domeDark = Color(0xFF2B6B57);
  static const _gold = Color(0xFFC9A24B);
  static const _opening = Color(0xFF7C8F7F);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.clipRect(Offset.zero & size);

    final ground = showWaves ? size.height * 0.80 : size.height;
    if (showGarden) _hills(canvas, size, ground);

    // Satu satuan = tinggi masjid beserta menaranya.
    final unit = ground * 0.94 * scale;
    canvas.save();
    canvas.translate(size.width * alignment, ground);
    canvas.scale(unit);
    _mosque(canvas);
    canvas.restore();

    if (showGarden) _garden(canvas, size, ground);
    if (showWaves) _waves(canvas, size);
    canvas.restore();
  }

  void _hills(Canvas canvas, Size size, double ground) {
    final w = size.width;
    final far = Path()
      ..moveTo(0, ground * 0.74)
      ..quadraticBezierTo(w * 0.18, ground * 0.58, w * 0.42, ground * 0.74)
      ..quadraticBezierTo(w * 0.72, ground * 0.56, w, ground * 0.70)
      ..lineTo(w, size.height)
      ..lineTo(0, size.height)
      ..close();
    canvas.drawPath(
      far,
      Paint()..color = AppColors.sage.withValues(alpha: 0.35),
    );
  }

  /// Digambar dengan titik nol di tengah dasar bangunan; y ke atas negatif.
  void _mosque(Canvas canvas) {
    _minaret(canvas, 0.47, 0.98, 0.075);
    _minaret(canvas, -0.45, 0.66, 0.055);

    // Sayap bangunan.
    _wall(canvas, const Rect.fromLTRB(-0.40, -0.25, 0.40, 0));
    _dome(canvas, const Offset(-0.29, -0.25), 0.075);
    _dome(canvas, const Offset(0.29, -0.25), 0.075);

    // Bangunan utama dan kubah besar.
    _wall(canvas, const Rect.fromLTRB(-0.21, -0.36, 0.21, 0));
    _wall(canvas, const Rect.fromLTRB(-0.175, -0.42, 0.175, -0.36));
    for (var i = -3; i <= 3; i++) {
      _arch(canvas, i * 0.046, -0.365, 0.020, 0.038);
    }
    _dome(canvas, const Offset(0, -0.42), 0.185);

    // Pintu dan jendela.
    _arch(canvas, 0, 0, 0.13, 0.25, frame: true);
    for (final x in [-0.145, 0.145]) {
      _arch(canvas, x, -0.07, 0.055, 0.15);
    }
    for (final x in [-0.345, -0.27, 0.27, 0.345]) {
      _arch(canvas, x, -0.04, 0.042, 0.13);
    }
  }

  void _wall(Canvas canvas, Rect rect) {
    canvas.drawRect(rect, _horizontal(rect, _wallLight, _wallShade));
    // Lis atap.
    canvas.drawRect(
      Rect.fromLTRB(
        rect.left - 0.008,
        rect.top - 0.006,
        rect.right + 0.008,
        rect.top + 0.008,
      ),
      Paint()..color = _gold.withValues(alpha: 0.55),
    );
  }

  void _dome(Canvas canvas, Offset base, double r) {
    final top = base.dy - r * 1.45;
    final path = Path()
      ..moveTo(base.dx - r * 0.90, base.dy)
      ..cubicTo(
        base.dx - r * 1.22,
        base.dy - r * 0.62,
        base.dx - r * 0.62,
        base.dy - r * 1.08,
        base.dx,
        top,
      )
      ..cubicTo(
        base.dx + r * 0.62,
        base.dy - r * 1.08,
        base.dx + r * 1.22,
        base.dy - r * 0.62,
        base.dx + r * 0.90,
        base.dy,
      )
      ..close();
    final bounds = path.getBounds();
    canvas.drawPath(path, _horizontal(bounds, _domeLight, _domeDark));

    // Rusuk kubah.
    final rib = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = r * 0.025
      ..color = Colors.white.withValues(alpha: 0.28);
    for (final bend in [-0.62, -0.22, 0.22, 0.62]) {
      canvas.drawPath(
        Path()
          ..moveTo(base.dx + r * bend * 0.92, base.dy)
          ..quadraticBezierTo(
            base.dx + r * bend * 1.35,
            base.dy - r * 0.80,
            base.dx,
            top,
          ),
        rib,
      );
    }
    _finial(canvas, Offset(base.dx, top), r * 0.38);
  }

  void _finial(Canvas canvas, Offset base, double h) {
    final paint = Paint()..color = _gold;
    canvas.drawRect(
      Rect.fromLTWH(base.dx - h * 0.05, base.dy - h * 0.6, h * 0.1, h * 0.7),
      paint,
    );
    canvas.drawCircle(base.translate(0, -h * 0.2), h * 0.12, paint);
    // Bulan sabit.
    final centre = base.translate(0, -h * 0.85);
    canvas.drawPath(
      Path.combine(
        PathOperation.difference,
        Path()..addOval(Rect.fromCircle(center: centre, radius: h * 0.26)),
        Path()..addOval(
          Rect.fromCircle(
            center: centre.translate(h * 0.10, -h * 0.08),
            radius: h * 0.21,
          ),
        ),
      ),
      paint,
    );
  }

  void _minaret(Canvas canvas, double x, double h, double w) {
    final body = Rect.fromLTRB(x - w / 2, -h * 0.80, x + w / 2, 0);
    canvas.drawRect(body, _horizontal(body, _wallLight, _wallShade));

    for (final level in [0.42, 0.68]) {
      final y = -h * level;
      final balcony = Rect.fromLTRB(x - w * 0.8, y - 0.014, x + w * 0.8, y);
      canvas.drawRect(balcony, _horizontal(balcony, _wallLight, _gold));
    }
    _arch(canvas, x, -h * 0.70, w * 0.42, h * 0.075);
    _arch(canvas, x, -h * 0.50, w * 0.36, h * 0.09);
    _arch(canvas, x, -h * 0.22, w * 0.36, h * 0.09);
    _dome(canvas, Offset(x, -h * 0.80), w * 0.56);
  }

  void _arch(
    Canvas canvas,
    double x,
    double bottom,
    double w,
    double h, {
    bool frame = false,
  }) {
    Path shape(double w, double h) => Path()
      ..moveTo(x - w / 2, bottom)
      ..lineTo(x - w / 2, bottom - h * 0.58)
      ..quadraticBezierTo(x - w / 2, bottom - h * 0.84, x, bottom - h)
      ..quadraticBezierTo(
        x + w / 2,
        bottom - h * 0.84,
        x + w / 2,
        bottom - h * 0.58,
      )
      ..lineTo(x + w / 2, bottom)
      ..close();

    if (frame) {
      canvas.drawPath(
        shape(w * 1.3, h * 1.15),
        Paint()..color = _gold.withValues(alpha: 0.6),
      );
    }
    canvas.drawPath(
      shape(w, h),
      Paint()..color = frame ? _domeDark : _opening.withValues(alpha: 0.75),
    );
  }

  void _garden(Canvas canvas, Size size, double ground) {
    final random = math.Random(7);
    const greens = [
      Color(0xFF7FA67E),
      Color(0xFF5B8F6C),
      MosqueScene.gardenFront,
    ];
    final step = ground * 0.085;

    for (final (row, green) in greens.indexed) {
      final paint = Paint()..color = green;
      for (var x = -step; x < size.width + step; x += step * 0.8) {
        // Taman lebih rendah di depan pintu masjid.
        final distance =
            ((x - size.width * alignment).abs() / (ground * scale * 0.55))
                .clamp(0.0, 1.0);
        final r = step * (0.55 + random.nextDouble() * 0.45);
        final lift = ground * (0.02 + 0.09 * distance) * (1 - row * 0.38);
        canvas.drawCircle(
          Offset(x + random.nextDouble() * step * 0.4, ground - lift),
          r,
          paint,
        );
      }
    }
  }

  void _waves(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    void wave(double left, double dip, double right, Color color) {
      canvas.drawPath(
        Path()
          ..moveTo(0, h * left)
          ..cubicTo(
            w * 0.30,
            h * (left + dip),
            w * 0.62,
            h * (right + dip),
            w,
            h * right,
          )
          ..lineTo(w, h)
          ..lineTo(0, h)
          ..close(),
        Paint()..color = color,
      );
    }

    wave(0.76, 0.12, 0.70, AppColors.sage);
    wave(0.79, 0.12, 0.74, const Color(0xFF2F6F5B));
    wave(0.82, 0.13, 0.79, AppColors.forestGreen);
  }

  static Paint _horizontal(Rect rect, Color from, Color to) =>
      Paint()..shader = LinearGradient(colors: [from, to]).createShader(rect);

  @override
  bool shouldRepaint(_MosquePainter old) =>
      old.alignment != alignment ||
      old.scale != scale ||
      old.showGarden != showGarden ||
      old.showWaves != showWaves;
}
