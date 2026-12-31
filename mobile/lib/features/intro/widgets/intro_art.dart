import 'dart:math' as math;
import 'dart:ui' show PointMode;

import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/mosque_scene.dart';
import '../../home/presentation/widgets/lantern_art.dart';

enum IntroScene { quran, prayer, dzikir, welcome }

/// Ilustrasi perkenalan: relung masjid dengan isi menurut [scene].
///
/// Digambar dengan kode pada bidang 300 x 300, seperti ilustrasi lainnya.
class IntroArt extends StatelessWidget {
  const IntroArt({
    super.key,
    required this.scene,
    this.ambient = kAlwaysCompleteAnimation,
  });

  final IntroScene scene;

  /// Dari 0 sampai 1. Ayunan lentera mereda menuju 1, lalu diam.
  final Animation<double> ambient;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: FittedBox(
      child: SizedBox.square(
        dimension: 300,
        child: Stack(
          children: [
            Positioned.fill(
              child: RepaintBoundary(
                child: CustomPaint(painter: _NichePainter(scene)),
              ),
            ),
            if (scene == IntroScene.prayer)
              const Positioned.fill(
                child: ClipPath(
                  clipper: _NicheClipper(),
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(56, 92, 56, 44),
                    child: MosqueScene(scale: 0.98),
                  ),
                ),
              ),
            if (scene == IntroScene.welcome)
              Positioned(
                left: 90,
                right: 90,
                top: 92,
                height: 128,
                child: Image.asset('assets/images/salima_symbol.png'),
              ),
            if (scene == IntroScene.quran || scene == IntroScene.dzikir)
              Positioned.fill(
                child: RepaintBoundary(
                  child: CustomPaint(painter: _LanternPainter(ambient)),
                ),
              ),
          ],
        ),
      ),
    ),
  );
}

const _gold = Color(0xFFC9A24B);
const _floor = 256.0;

/// Lengkung runcing dengan dasar di [_floor], diperluas sejauh [grow].
Path _niche([double grow = 0]) {
  final left = 60 - grow;
  final right = 240 + grow;
  final top = 22 - grow * 1.35;
  return Path()
    ..moveTo(left, _floor)
    ..lineTo(left, 128)
    ..cubicTo(left, 78, 128, 66, 150, top)
    ..cubicTo(172, 66, right, 78, right, 128)
    ..lineTo(right, _floor)
    ..close();
}

class _NicheClipper extends CustomClipper<Path> {
  const _NicheClipper();

  @override
  Path getClip(Size size) => _niche();

  @override
  bool shouldReclip(_NicheClipper oldClipper) => false;
}

class _NichePainter extends CustomPainter {
  const _NichePainter(this.scene);

  final IntroScene scene;

  /// Warna dalam relung, dari atas ke bawah.
  List<Color> get _inside => switch (scene) {
    IntroScene.quran => const [Color(0xFF8FBBB0), Color(0xFFDDEBDD)],
    IntroScene.prayer => const [Color(0xFF5FA08E), Color(0xFFFBE3B0)],
    IntroScene.dzikir => const [Color(0xFF1C5D4C), Color(0xFF3F8068)],
    IntroScene.welcome => const [Color(0xFFFFFFFF), Color(0xFFF8EFD6)],
  };

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawOval(
      const Rect.fromLTRB(14, 236, 286, 282),
      Paint()..color = const Color(0xFFEDE3CB),
    );

    // Bingkai berlapis, lalu isi relung.
    canvas.drawPath(_niche(17), Paint()..color = const Color(0xFFEFE4CC));
    canvas.drawPath(_niche(11), Paint()..color = const Color(0xFFFFFBF1));
    canvas.drawPath(
      _niche(11),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4
        ..color = _gold.withValues(alpha: 0.8),
    );
    final niche = _niche();
    canvas.drawPath(
      niche,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: _inside,
        ).createShader(niche.getBounds()),
    );

    switch (scene) {
      case IntroScene.quran:
        _lattice(canvas, niche, Colors.white.withValues(alpha: 0.32));
        _plant(canvas);
        _rehal(canvas);
      case IntroScene.prayer:
        _sun(canvas);
      case IntroScene.dzikir:
        _lattice(canvas, niche, Colors.white.withValues(alpha: 0.09));
        _tasbih(canvas);
      case IntroScene.welcome:
        _lattice(canvas, niche, _gold.withValues(alpha: 0.13));
        _plant(canvas);
    }
  }

  /// Bintang segi delapan berulang.
  void _lattice(Canvas canvas, Path niche, Color color) {
    canvas.save();
    canvas.clipPath(niche);
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = color;
    final star = Rect.fromCircle(center: Offset.zero, radius: 9);
    for (var y = 20.0; y < _floor; y += 26) {
      for (var x = 46.0; x < 260; x += 26) {
        canvas.save();
        canvas.translate(x, y);
        canvas.drawRect(star, line);
        canvas.rotate(math.pi / 4);
        canvas.drawRect(star, line);
        canvas.restore();
      }
    }
    canvas.restore();
  }

  void _sun(Canvas canvas) {
    const centre = Offset(112, 112);
    canvas.drawCircle(
      centre,
      46,
      Paint()
        ..shader = const RadialGradient(
          colors: [Color(0xAAFFF1C4), Color(0x00FFF1C4)],
        ).createShader(Rect.fromCircle(center: centre, radius: 46)),
    );
    canvas.drawCircle(centre, 11, Paint()..color = const Color(0xFFFFF3CF));
  }

  void _plant(Canvas canvas) {
    const base = Offset(44, 232);
    for (final (angle, length) in const [
      (-2.45, 44.0),
      (-0.70, 42.0),
      (-2.05, 62.0),
      (-1.10, 58.0),
      (-1.57, 74.0),
    ]) {
      canvas.save();
      canvas.translate(base.dx, base.dy);
      canvas.rotate(angle);
      final leaf = Path()
        ..quadraticBezierTo(length * 0.5, -length * 0.30, length, 0)
        ..quadraticBezierTo(length * 0.5, length * 0.30, 0, 0);
      canvas.drawPath(
        leaf,
        Paint()
          ..shader = const LinearGradient(
            colors: [Color(0xFF4E8F6A), Color(0xFFB4D3A0)],
          ).createShader(leaf.getBounds()),
      );
      canvas.drawLine(
        Offset.zero,
        Offset(length * 0.88, 0),
        Paint()
          ..color = const Color(0x66FFFFFF)
          ..strokeWidth = 1,
      );
      canvas.restore();
    }

    final pot = Path()
      ..moveTo(23, 228)
      ..lineTo(65, 228)
      ..quadraticBezierTo(64, 258, 54, 264)
      ..lineTo(34, 264)
      ..quadraticBezierTo(24, 258, 23, 228)
      ..close();
    canvas.drawPath(
      pot,
      Paint()
        ..shader = const LinearGradient(
          colors: [Color(0xFFFFFBF1), Color(0xFFD9C9A5)],
        ).createShader(pot.getBounds()),
    );
    canvas.drawRRect(
      RRect.fromLTRBR(20, 224, 68, 231, const Radius.circular(3)),
      Paint()..color = _gold,
    );
  }

  /// Al-Qur'an terbuka di atas rehal. Tulisannya hanya berupa garis.
  void _rehal(Canvas canvas) {
    canvas.drawOval(
      const Rect.fromLTRB(82, 250, 222, 270),
      Paint()
        ..color = const Color(0x40000000)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6),
    );

    for (final side in const [-1.0, 1.0]) {
      canvas.save();
      canvas.translate(150, 0);
      canvas.scale(side, 1);
      final plank = Path()
        ..moveTo(-74, 180)
        ..lineTo(-58, 176)
        ..lineTo(62, 256)
        ..quadraticBezierTo(60, 266, 48, 264)
        ..close();
      canvas.drawPath(
        plank,
        Paint()
          ..shader = LinearGradient(
            colors: side < 0
                ? const [Color(0xFF7A4B28), Color(0xFF945F35)]
                : const [Color(0xFFB57A45), Color(0xFF8A5630)],
          ).createShader(plank.getBounds()),
      );
      canvas.drawLine(
        const Offset(-58, 182),
        const Offset(50, 256),
        Paint()
          ..color = _gold.withValues(alpha: 0.55)
          ..strokeWidth = 1.4,
      );
      canvas.restore();
    }

    for (final side in const [-1.0, 1.0]) {
      canvas.save();
      canvas.translate(150, 0);
      canvas.scale(side, 1);
      _page(canvas);
      canvas.restore();
    }
    canvas.drawLine(
      const Offset(150, 152),
      const Offset(150, 204),
      Paint()
        ..color = const Color(0x55805A2C)
        ..strokeWidth = 1.6,
    );
  }

  /// Titik pada halaman kanan: [u] dari punggung buku ke tepi luar, [v] dari
  /// atas ke bawah.
  static Offset _onPage(double u, double v) {
    final x = u * (74 + 14 * v);
    final y = 152 + 50 * v - u * 22 - math.sin(u * math.pi) * 9;
    return Offset(x, y);
  }

  static Path _pageShape(double inset) {
    final from = inset;
    final to = 1 - inset;
    Iterable<double> steps(double a, double b) =>
        Iterable.generate(13, (i) => a + (b - a) * i / 12);
    return Path()..addPolygon([
      for (final u in steps(from, to)) _onPage(u, from),
      for (final u in steps(to, from)) _onPage(u, to),
    ], true);
  }

  void _page(Canvas canvas) {
    final page = _pageShape(0);
    canvas.drawPath(
      page.shift(const Offset(3, 9)),
      Paint()..color = AppColors.forestGreen,
    );
    for (var i = 6; i > 0; i -= 2) {
      canvas.drawPath(
        page.shift(Offset(i / 4, i.toDouble())),
        Paint()
          ..color = i == 4 ? const Color(0xFFD8C69A) : const Color(0xFFF1E4C4),
      );
    }
    canvas.drawPath(
      page,
      Paint()
        ..shader = const LinearGradient(
          colors: [Color(0xFFE6D6B0), Color(0xFFFFFBF0), Color(0xFFFFF8E6)],
          stops: [0, 0.22, 1],
        ).createShader(page.getBounds()),
    );
    canvas.drawPath(
      _pageShape(0.09),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2
        ..color = _gold,
    );

    final ink = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5
      ..strokeCap = StrokeCap.round
      ..color = AppColors.forestGreen.withValues(alpha: 0.45);
    for (var line = 0; line < 7; line++) {
      final v = 0.20 + line * 0.10;
      canvas.drawPoints(PointMode.polygon, [
        for (var i = 0; i <= 10; i++) _onPage(0.17 + i * 0.066, v),
      ], ink);
    }
  }

  void _tasbih(Canvas canvas) {
    void bead(Offset at, double radius, List<Color> colors) {
      canvas.drawCircle(
        at.translate(1.5, 3),
        radius,
        Paint()..color = const Color(0x40000000),
      );
      canvas.drawCircle(
        at,
        radius,
        Paint()
          ..shader = RadialGradient(
            center: const Alignment(-0.4, -0.5),
            colors: colors,
          ).createShader(Rect.fromCircle(center: at, radius: radius)),
      );
    }

    const wood = [Color(0xFFFFEFC4), Color(0xFFD9AE5C)];
    const marker = [Color(0xFFFFFFFF), Color(0xFF9CC7B2)];

    // 33 butir melingkar, dengan ruang di bawah untuk kepala tasbih.
    const centre = Offset(150, 134);
    const count = 33;
    for (var i = 0; i < count; i++) {
      final angle = math.pi / 2 + (i + 1) / (count + 1) * 2 * math.pi;
      // Mengerucut ke bawah.
      final drop = math.max(0, math.sin(angle)) * 8;
      bead(
        centre + Offset(math.cos(angle) * 55, math.sin(angle) * 55 + drop),
        i == 11 || i == 21 ? 6.4 : 5.2,
        i == 11 || i == 21 ? marker : wood,
      );
    }

    final gold = Paint()..color = _gold;
    canvas.drawRRect(
      RRect.fromLTRBR(146, 198, 154, 220, const Radius.circular(4)),
      gold,
    );
    bead(const Offset(150, 199), 7.5, marker);
    for (var i = -3; i <= 3; i++) {
      canvas.drawLine(
        Offset(150 + i * 0.9, 220),
        Offset(150 + i * 2.6, 246),
        Paint()
          ..color = i.isEven ? _gold : AppColors.softGold
          ..strokeWidth = 2.4
          ..strokeCap = StrokeCap.round,
      );
    }
    canvas.drawRRect(
      RRect.fromLTRBR(144.5, 216, 155.5, 222, const Radius.circular(2)),
      gold,
    );
  }

  @override
  bool shouldRepaint(_NichePainter old) => old.scene != scene;
}

class _LanternPainter extends CustomPainter {
  _LanternPainter(this.ambient) : super(repaint: ambient);

  final Animation<double> ambient;

  @override
  void paint(Canvas canvas, Size size) {
    final calming = 1 - Curves.easeIn.transform(ambient.value);
    final time = ambient.value * 2 * math.pi;

    canvas.translate(258, 0);
    canvas.rotate(math.sin(time * 3) * 0.05 * calming);
    canvas.drawLine(
      Offset.zero,
      const Offset(0, 48),
      Paint()
        ..color = _gold
        ..strokeWidth = 1.4,
    );
    canvas.translate(-47 * 0.8, 46 - 18 * 0.8);
    canvas.scale(0.8);
    LanternArt.paintLantern(canvas, math.sin(time * 9) * calming);
  }

  @override
  bool shouldRepaint(_LanternPainter old) => old.ambient != ambient;
}
