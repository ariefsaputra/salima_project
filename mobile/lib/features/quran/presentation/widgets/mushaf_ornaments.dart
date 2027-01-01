import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../data/models/surah.dart';

/// Warna lembar mushaf.
abstract final class MushafColors {
  static const paper = Color(0xFFFFFDF5);
  static const ink = Color(0xFF17211C);
  static const gold = Color(0xFFC9A654);

  /// Garis tepi kartu kepala surah dan kartu ayat.
  static const cardBorder = Color(0x66C9A654);

  /// Emas yang cukup gelap untuk dibaca di atas [paper].
  static const ayahNumber = Color(0xFF8C6A1F);
}

/// Lembar mushaf: kertas berbingkai iluminasi, dengan nomor halaman di bawah.
class MushafSheet extends StatelessWidget {
  const MushafSheet({super.key, required this.number, required this.child});

  final int number;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    // Dua halaman pembuka berbaris pendek, sehingga bingkainya bisa lebih tebal
    // seperti pada mushaf cetak.
    final band = number <= 2 ? 20.0 : 7.0;

    return Stack(
      children: [
        Positioned.fill(
          child: RepaintBoundary(
            child: CustomPaint(
              painter: _SheetPainter(band: band, spineOnLeft: number.isOdd),
            ),
          ),
        ),
        Padding(
          padding: EdgeInsets.fromLTRB(
            _SheetPainter.margin + band + 6,
            _SheetPainter.margin + band + 3,
            _SheetPainter.margin + band + 6,
            _SheetPainter.bottomMargin + band + 10,
          ),
          child: child,
        ),
        Positioned(
          left: 0,
          right: 0,
          bottom: 2,
          child: Center(child: _PageNumber(number)),
        ),
      ],
    );
  }
}

class _PageNumber extends StatelessWidget {
  const _PageNumber(this.number);

  final int number;

  @override
  Widget build(BuildContext context) {
    // Nomor yang sama sudah dibacakan dari judul layar.
    return ExcludeSemantics(
      child: CustomPaint(
        painter: const _CartouchePainter(),
        child: SizedBox(
          width: 64,
          height: 24,
          child: Center(
            child: Text(
              _arabicDigits(number),
              textScaler: TextScaler.noScaling,
              style: const TextStyle(
                fontFamily: AppTypography.arabicFont,
                fontSize: 14,
                height: 1.2,
                color: AppColors.forestGreen,
              ),
            ),
          ),
        ),
      ),
    );
  }

  static String _arabicDigits(int number) => String.fromCharCodes(
    '$number'.codeUnits.map((digit) => digit - 0x30 + 0x660),
  );
}

/// Kepala surah: medali nama surah di atas bidang hijau berornamen emas.
class SurahBanner extends StatelessWidget {
  const SurahBanner({
    super.key,
    required this.surah,
    required this.fontSize,
    this.topRadius = 0,
  });

  final Surah surah;
  final double fontSize;

  /// Lengkung kedua sudut atas, jika banner ini menjadi bagian atas kartu.
  final double topRadius;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: _BannerPainter(topRadius),
      child: FractionallySizedBox(
        widthFactor: 0.42,
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            'سورة ${surah.nameArabic}',
            textDirection: TextDirection.rtl,
            maxLines: 1,
            textScaler: TextScaler.noScaling,
            style: TextStyle(
              fontFamily: AppTypography.arabicFont,
              fontSize: fontSize * 0.88,
              color: AppColors.forestGreen,
            ),
          ),
        ),
      ),
    );
  }
}

/// Garis emas tipis dengan bunga di tengahnya.
class OrnamentDivider extends StatelessWidget {
  const OrnamentDivider({super.key});

  @override
  Widget build(BuildContext context) =>
      const CustomPaint(painter: _DividerPainter(), size: Size(180, 14));
}

Paint _stroke(double width, [Color color = MushafColors.gold]) => Paint()
  ..style = PaintingStyle.stroke
  ..strokeWidth = width
  ..color = color;

/// Bintang segi delapan dari dua bujur sangkar.
Path _star(Offset center, double radius) {
  final path = Path();
  for (var i = 0; i < 16; i++) {
    final r = i.isEven ? radius : radius * 0.765;
    final angle = i * math.pi / 8;
    final point = center + Offset(math.cos(angle), math.sin(angle)) * r;
    i == 0 ? path.moveTo(point.dx, point.dy) : path.lineTo(point.dx, point.dy);
  }
  return path..close();
}

/// Kelopak runcing dari [from] ke [to].
Path _petal(Offset from, Offset to, double width) {
  final middle = Offset.lerp(from, to, 0.5)!;
  final direction = (to - from) / (to - from).distance;
  final side = Offset(-direction.dy, direction.dx) * width;
  final (a, b) = (middle + side, middle - side);

  return Path()
    ..moveTo(from.dx, from.dy)
    ..quadraticBezierTo(a.dx, a.dy, to.dx, to.dy)
    ..quadraticBezierTo(b.dx, b.dy, from.dx, from.dy);
}

/// Bunga berkelopak empat dengan jari-jari [rx] dan [ry].
void _flower(Canvas canvas, Offset center, double rx, double ry, Paint paint) {
  final width = math.min(rx, ry) * 0.55;
  for (final tip in [Offset(rx, 0), Offset(-rx, 0)]) {
    canvas.drawPath(_petal(center, center + tip, width), paint);
  }
  for (final tip in [Offset(0, ry), Offset(0, -ry)]) {
    canvas.drawPath(_petal(center, center + tip, width), paint);
  }
}

/// Medali memanjang dengan ujung runcing.
Path _medallion(Rect rect) {
  final shoulder = rect.height * 0.62;
  final middle = rect.center.dy;

  return Path()
    ..moveTo(rect.left, middle)
    ..quadraticBezierTo(
      rect.left + shoulder * 0.55,
      middle - rect.height * 0.08,
      rect.left + shoulder,
      rect.top,
    )
    ..lineTo(rect.right - shoulder, rect.top)
    ..quadraticBezierTo(
      rect.right - shoulder * 0.55,
      middle - rect.height * 0.08,
      rect.right,
      middle,
    )
    ..quadraticBezierTo(
      rect.right - shoulder * 0.55,
      middle + rect.height * 0.08,
      rect.right - shoulder,
      rect.bottom,
    )
    ..lineTo(rect.left + shoulder, rect.bottom)
    ..quadraticBezierTo(
      rect.left + shoulder * 0.55,
      middle + rect.height * 0.08,
      rect.left,
      middle,
    )
    ..close();
}

class _SheetPainter extends CustomPainter {
  const _SheetPainter({required this.band, required this.spineOnLeft});

  static const margin = 4.0;

  /// Nomor halaman menutupi sisi bawah bingkai.
  static const bottomMargin = 10.0;

  final double band;

  /// Halaman ganjil berada di kanan, jadi punggung bukunya di kiri.
  final bool spineOnLeft;

  @override
  void paint(Canvas canvas, Size size) {
    final page = Offset.zero & size;
    canvas.drawRect(page, Paint()..color = MushafColors.paper);

    final outer = Rect.fromLTRB(
      margin,
      margin,
      size.width - margin,
      size.height - bottomMargin,
    );
    final inner = outer.deflate(band);
    if (inner.width <= 0 || inner.height <= 0) return;

    canvas.drawDRRect(
      RRect.fromRectAndRadius(outer, const Radius.circular(2)),
      RRect.fromRectAndRadius(inner, Radius.zero),
      Paint()..color = AppColors.forestGreen,
    );

    final ornament = Paint()..color = MushafColors.gold;
    final half = band / 2;
    _side(canvas, outer.topLeft, outer.width, ornament);
    _side(canvas, outer.bottomLeft.translate(0, -band), outer.width, ornament);
    for (final x in [outer.left, outer.right - band]) {
      canvas.save();
      canvas.translate(x + band, outer.top);
      canvas.rotate(math.pi / 2);
      _side(canvas, Offset.zero, outer.height, ornament);
      canvas.restore();
    }

    canvas.drawRect(outer, _stroke(1.2));
    canvas.drawRect(inner, _stroke(1));
    canvas.drawRect(
      inner.deflate(2.5),
      _stroke(0.5, MushafColors.gold.withValues(alpha: 0.7)),
    );

    for (final corner in [
      outer.topLeft.translate(half, half),
      outer.topRight.translate(-half, half),
      outer.bottomLeft.translate(half, -half),
      outer.bottomRight.translate(-half, -half),
    ]) {
      final star = _star(corner, band * 0.72);
      canvas.drawPath(star, Paint()..color = MushafColors.paper);
      canvas.drawPath(star, _stroke(1));
      _flower(canvas, corner, band * 0.42, band * 0.42, ornament);
    }

    final spine = Rect.fromLTWH(
      spineOnLeft ? 0 : size.width - 14,
      0,
      14,
      size.height,
    );
    canvas.drawRect(
      spine,
      Paint()
        ..shader = LinearGradient(
          begin: spineOnLeft ? Alignment.centerLeft : Alignment.centerRight,
          end: spineOnLeft ? Alignment.centerRight : Alignment.centerLeft,
          colors: const [Color(0x2E4A3B1A), Color(0x004A3B1A)],
        ).createShader(spine),
    );
  }

  /// Deretan bunga di satu sisi bingkai, tanpa kedua sudutnya.
  void _side(Canvas canvas, Offset start, double length, Paint paint) {
    final from = band;
    final span = length - band * 2;
    final count = math.max(1, (span / (band * 1.5)).round());
    final step = span / count;

    for (var i = 0; i < count; i++) {
      final center = start + Offset(from + step * (i + 0.5), band / 2);
      _flower(canvas, center, step * 0.4, band * 0.34, paint);
      if (i > 0) {
        canvas.drawCircle(center - Offset(step / 2, 0), band * 0.08, paint);
      }
    }
  }

  @override
  bool shouldRepaint(_SheetPainter old) =>
      old.band != band || old.spineOnLeft != spineOnLeft;
}

class _CartouchePainter extends CustomPainter {
  const _CartouchePainter();

  @override
  void paint(Canvas canvas, Size size) {
    final path = _medallion((Offset.zero & size).deflate(0.6));
    canvas.drawPath(path, Paint()..color = MushafColors.paper);
    canvas.drawPath(path, _stroke(1.2));
  }

  @override
  bool shouldRepaint(_CartouchePainter old) => false;
}

class _DividerPainter extends CustomPainter {
  const _DividerPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final ornament = Paint()..color = MushafColors.gold;

    _flower(canvas, center, size.height / 2, size.height / 2, ornament);
    for (final side in [-1.0, 1.0]) {
      final start = center + Offset(side * (size.height / 2 + 6), 0);
      canvas.drawCircle(start, 1.5, ornament);
      canvas.drawLine(
        start + Offset(side * 6, 0),
        center + Offset(side * size.width / 2, 0),
        _stroke(0.8),
      );
    }
  }

  @override
  bool shouldRepaint(_DividerPainter old) => false;
}

class _BannerPainter extends CustomPainter {
  const _BannerPainter(this.topRadius);

  final double topRadius;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final ornament = Paint()..color = MushafColors.gold;

    final shape = RRect.fromRectAndCorners(
      rect,
      topLeft: Radius.circular(topRadius),
      topRight: Radius.circular(topRadius),
    );
    canvas.drawRRect(shape, Paint()..color = AppColors.forestGreen);
    canvas.drawRRect(shape.deflate(0.6), _stroke(1.2));
    canvas.drawRRect(shape.deflate(3), _stroke(0.6));

    final h = size.height;
    final medallion = Rect.fromCenter(
      center: rect.center,
      width: size.width * 0.58,
      height: h - 6,
    );

    // Sulur di kiri dan kanan medali.
    final space = medallion.left - 6;
    final count = math.max(1, (space / (h * 0.62)).round());
    final step = space / count;
    for (final mirror in [1.0, -1.0]) {
      canvas.save();
      canvas.translate(mirror == 1 ? 0 : size.width, 0);
      canvas.scale(mirror, 1);
      for (var i = 0; i < count; i++) {
        final center = Offset(5 + step * (i + 0.5), h / 2);
        _flower(canvas, center, step * 0.36, h * 0.26, ornament);
        canvas.drawCircle(
          center,
          h * 0.055,
          Paint()..color = AppColors.forestGreen,
        );
        final edge = center + Offset(step / 2, 0);
        for (final y in [-1.0, 1.0]) {
          canvas.drawPath(
            _petal(
              edge + Offset(-step * 0.24, y * h * 0.34),
              edge + Offset(step * 0.24, y * h * 0.34),
              h * 0.09,
            ),
            ornament,
          );
        }
      }
      canvas.restore();
    }

    final path = _medallion(medallion);
    canvas.drawPath(path, Paint()..color = AppColors.forestGreen);
    canvas.drawPath(path, Paint()..color = MushafColors.paper);
    canvas.drawPath(path, _stroke(1.4));
    canvas.drawPath(_medallion(medallion.deflate(h * 0.08)), _stroke(0.6));
  }

  @override
  bool shouldRepaint(_BannerPainter old) => old.topRadius != topRadius;
}
