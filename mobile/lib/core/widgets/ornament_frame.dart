import 'package:flutter/material.dart';

/// Bingkai emas dengan ornamen di keempat sudut, untuk judul surah.
class OrnamentFrame extends StatelessWidget {
  const OrnamentFrame({super.key, required this.child, this.corner = 18});

  final Widget child;

  /// Ukuran ornamen sudut.
  final double corner;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(painter: _FramePainter(corner), child: child);
  }
}

class _FramePainter extends CustomPainter {
  const _FramePainter(this.corner);

  final double corner;

  static const _gold = Color(0xFFCDAE62);

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2
      ..color = _gold;

    canvas.drawRect(rect, Paint()..color = const Color(0xFFFCF6E6));
    canvas.drawRect(rect.deflate(0.6), line);

    // Garis dalam melengkung masuk di tiap sudut.
    final inner = rect.deflate(4);
    final notch = Radius.circular(corner * 0.55);
    final n = notch.x;
    canvas.drawPath(
      Path()
        ..moveTo(inner.left + n, inner.top)
        ..lineTo(inner.right - n, inner.top)
        ..arcToPoint(
          Offset(inner.right, inner.top + n),
          radius: notch,
          clockwise: false,
        )
        ..lineTo(inner.right, inner.bottom - n)
        ..arcToPoint(
          Offset(inner.right - n, inner.bottom),
          radius: notch,
          clockwise: false,
        )
        ..lineTo(inner.left + n, inner.bottom)
        ..arcToPoint(
          Offset(inner.left, inner.bottom - n),
          radius: notch,
          clockwise: false,
        )
        ..lineTo(inner.left, inner.top + n)
        ..arcToPoint(
          Offset(inner.left + n, inner.top),
          radius: notch,
          clockwise: false,
        ),
      line..strokeWidth = 0.8,
    );

    for (final (x, y) in const [(0, 0), (1, 0), (1, 1), (0, 1)]) {
      canvas.save();
      canvas.translate(x * size.width, y * size.height);
      canvas.scale(x == 0 ? 1 : -1, y == 0 ? 1 : -1);
      _cornerOrnament(canvas);
      canvas.restore();
    }
  }

  void _cornerOrnament(Canvas canvas) {
    final c = corner;
    final fill = Paint()..color = _gold.withValues(alpha: 0.85);

    Path leaf(Offset tip, Offset bendA, Offset bendB) => Path()
      ..moveTo(c * 0.30, c * 0.30)
      ..quadraticBezierTo(bendA.dx, bendA.dy, tip.dx, tip.dy)
      ..quadraticBezierTo(bendB.dx, bendB.dy, c * 0.30, c * 0.30);

    canvas.drawPath(
      leaf(
        Offset(c, c),
        Offset(c * 0.85, c * 0.40),
        Offset(c * 0.40, c * 0.85),
      ),
      fill,
    );
    canvas.drawPath(
      leaf(
        Offset(c * 1.45, c * 0.42),
        Offset(c * 0.85, c * 0.12),
        Offset(c * 0.85, c * 0.62),
      ),
      fill,
    );
    canvas.drawPath(
      leaf(
        Offset(c * 0.42, c * 1.45),
        Offset(c * 0.12, c * 0.85),
        Offset(c * 0.62, c * 0.85),
      ),
      fill,
    );
    canvas.drawCircle(Offset(c * 0.30, c * 0.30), c * 0.10, fill);
  }

  @override
  bool shouldRepaint(_FramePainter old) => old.corner != corner;
}
