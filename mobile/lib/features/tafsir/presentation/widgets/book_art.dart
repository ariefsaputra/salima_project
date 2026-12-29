import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';

const _gold = Color(0xFFD9B866);
const _paper = Color(0xFFF6EBCF);
const _paperShade = Color(0xFFD8C69A);

/// Tumpukan tiga buku untuk kartu kitab. Digambar dengan kode, seperti
/// ilustrasi masjid.
class BookStack extends StatelessWidget {
  const BookStack({super.key, required this.variant, this.size = 60});

  /// Menentukan urutan warna, supaya tiap kitab mudah dibedakan.
  final int variant;
  final double size;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: CustomPaint(
      size: Size.square(size),
      painter: _StackPainter(variant),
    ),
  );
}

class _StackPainter extends CustomPainter {
  const _StackPainter(this.variant);

  final int variant;

  static const _covers = [
    Color(0xFF2B6B57),
    Color(0xFFB98A45),
    Color(0xFF8A5A34),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 60);

    // Dari bawah ke atas. Digeser sedikit supaya tumpukannya tidak kaku.
    const shifts = [0.0, 3.0, -1.0];
    for (var i = 0; i < 3; i++) {
      final color = _covers[(variant + i * (variant.isEven ? 1 : 2)) % 3];
      canvas.save();
      canvas.translate(shifts[i], 38.0 - i * 11);
      _book(canvas, color, showsCover: i == 2);
      canvas.restore();
    }
  }

  void _book(Canvas canvas, Color color, {required bool showsCover}) {
    final dark = Color.lerp(color, Colors.black, 0.28)!;

    Path side(double top, double bottom) => Path()
      ..moveTo(6, top)
      ..lineTo(30, top + 8)
      ..lineTo(30, bottom + 8)
      ..lineTo(6, bottom)
      ..close();
    Path pages(double top, double bottom) => Path()
      ..moveTo(30, top + 8)
      ..lineTo(55, top)
      ..lineTo(55, bottom)
      ..lineTo(30, bottom + 8)
      ..close();

    canvas.drawPath(side(0, 10), Paint()..color = dark);
    canvas.drawPath(pages(0, 10), Paint()..color = color);
    canvas.drawPath(pages(2, 8), Paint()..color = _paper);
    for (final y in [4.0, 6.0]) {
      canvas.drawLine(
        Offset(30, y + 8),
        Offset(55, y),
        Paint()
          ..color = _paperShade
          ..strokeWidth = 0.6,
      );
    }
    // Garis emas di punggung buku.
    for (final x in [11.0, 25.0]) {
      final y = (x - 6) / 3;
      canvas.drawLine(
        Offset(x, y + 0.5),
        Offset(x, y + 9.5),
        Paint()
          ..color = _gold
          ..strokeWidth = 1.2,
      );
    }
    if (!showsCover) return;

    Path cover(double inset) => Path()
      ..moveTo(6 + inset * 2.2, 0)
      ..lineTo(31, -8.5 + inset * 0.75)
      ..lineTo(55 - inset * 2.2, 0)
      ..lineTo(30, 8 - inset * 0.75)
      ..close();
    canvas.drawPath(
      cover(0),
      Paint()..color = Color.lerp(color, Colors.white, 0.12)!,
    );
    canvas.drawPath(
      cover(2.4),
      Paint()
        ..color = _gold
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.8,
    );
  }

  @override
  bool shouldRepaint(_StackPainter old) => old.variant != variant;
}

/// Kitab berhias emas dengan daun, untuk kepala layar Tafsir.
class OrnateBook extends StatelessWidget {
  const OrnateBook({super.key});

  @override
  Widget build(BuildContext context) => const ExcludeSemantics(
    child: RepaintBoundary(
      child: AspectRatio(
        aspectRatio: 1,
        child: CustomPaint(painter: _OrnateBookPainter()),
      ),
    ),
  );
}

class _OrnateBookPainter extends CustomPainter {
  const _OrnateBookPainter();

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 200);

    canvas.drawCircle(
      const Offset(105, 100),
      110,
      Paint()
        ..shader =
            const RadialGradient(
              colors: [Color(0x66E9D58E), Color(0x00E9D58E)],
            ).createShader(
              Rect.fromCircle(center: const Offset(105, 100), radius: 110),
            ),
    );
    for (final (x, y, angle, length) in const [
      (70.0, 62.0, -2.3, 46.0),
      (84.0, 48.0, -1.75, 50.0),
      (100.0, 46.0, -1.1, 42.0),
      (44.0, 142.0, 2.75, 44.0),
      (50.0, 158.0, 2.2, 46.0),
      (40.0, 126.0, -2.9, 36.0),
    ]) {
      _leaf(canvas, Offset(x, y), angle, length);
    }

    canvas.save();
    canvas.translate(110, 104);
    canvas.rotate(0.22);
    canvas.skew(0, -0.08);
    _book(canvas);
    canvas.restore();
  }

  void _leaf(Canvas canvas, Offset base, double angle, double length) {
    canvas.save();
    canvas.translate(base.dx, base.dy);
    canvas.rotate(angle);
    final leaf = Path()
      ..quadraticBezierTo(length * 0.45, -length * 0.36, length, 0)
      ..quadraticBezierTo(length * 0.45, length * 0.36, 0, 0);
    canvas.drawPath(
      leaf,
      Paint()
        ..shader = const LinearGradient(
          colors: [Color(0xFF4E8F6A), Color(0xFFB9D79B)],
        ).createShader(leaf.getBounds()),
    );
    canvas.drawLine(
      Offset.zero,
      Offset(length * 0.9, 0),
      Paint()
        ..color = const Color(0x66FFFFFF)
        ..strokeWidth = 1,
    );
    canvas.restore();
  }

  void _book(Canvas canvas) {
    const cover = Rect.fromLTRB(-54, -70, 54, 66);
    RRect rounded(Rect rect, double radius) =>
        RRect.fromRectAndRadius(rect, Radius.circular(radius));
    Paint line(double width) => Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = width
      ..color = _gold;

    canvas.drawRRect(
      rounded(cover.translate(4, 20), 8),
      Paint()
        ..color = const Color(0x66000000)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 10),
    );
    // Sampul belakang, lalu halaman, lalu sampul depan.
    canvas.drawRRect(
      rounded(cover.translate(3, 14), 6),
      Paint()..color = const Color(0xFF0C3229),
    );
    for (var i = 11; i > 0; i--) {
      canvas.drawRRect(
        rounded(cover.deflate(2).translate(2, i.toDouble()), 4),
        Paint()..color = i.isEven ? _paper : _paperShade,
      );
    }
    canvas.drawRRect(
      rounded(cover, 6),
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF23695A), Color(0xFF0F3D32)],
        ).createShader(cover),
    );
    canvas.drawRRect(rounded(cover.deflate(5), 4), line(2));
    canvas.drawRRect(rounded(cover.deflate(9), 3), line(0.8));

    // Hiasan sudut.
    for (final (x, y) in const [(-1, -1), (1, -1), (1, 1), (-1, 1)]) {
      canvas.save();
      canvas.translate(x * 45.0, y < 0 ? -61 : 57);
      canvas.scale(-x.toDouble(), -y.toDouble());
      canvas.drawPath(
        Path()
          ..moveTo(0, 0)
          ..lineTo(20, 0)
          ..quadraticBezierTo(6, 6, 0, 20)
          ..close(),
        Paint()..color = _gold.withValues(alpha: 0.8),
      );
      canvas.restore();
    }

    // Medali: dua kelopak bersilang di dalam lingkaran, tanpa tulisan.
    const centre = Offset(0, -2);
    for (final (radius, width) in const [(31.0, 2.0), (27.0, 0.8)]) {
      canvas.drawCircle(centre, radius, line(width));
    }
    canvas.save();
    canvas.translate(centre.dx, centre.dy);
    for (var i = 0; i < 8; i++) {
      canvas.rotate(0.7853981634);
      canvas.drawPath(
        Path()
          ..quadraticBezierTo(9, -11, 0, -23)
          ..quadraticBezierTo(-9, -11, 0, 0),
        i.isEven ? (Paint()..color = _gold.withValues(alpha: 0.55)) : line(1),
      );
    }
    canvas.restore();
    canvas.drawCircle(centre, 4, Paint()..color = AppColors.softGold);
  }

  @override
  bool shouldRepaint(_OrnateBookPainter old) => false;
}
