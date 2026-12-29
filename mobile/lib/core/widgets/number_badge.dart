import 'package:flutter/material.dart';

import '../theme/app_colors.dart';

/// Nomor di dalam bintang segi delapan, seperti tanda rub el hizb.
class NumberBadge extends StatelessWidget {
  const NumberBadge(this.number, {super.key, this.color = AppColors.sage});

  final int number;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return SizedBox.square(
      dimension: 38,
      child: CustomPaint(
        painter: _StarPainter(color),
        child: Center(
          child: Text(
            '$number',
            textScaler: TextScaler.noScaling,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: Theme.of(context).colorScheme.primary,
            ),
          ),
        ),
      ),
    );
  }
}

class _StarPainter extends CustomPainter {
  const _StarPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final square = Path()
      ..addRRect(
        RRect.fromRectAndRadius(
          Rect.fromCircle(center: Offset.zero, radius: size.width * 0.345),
          const Radius.circular(3),
        ),
      );
    final star = Path.combine(
      PathOperation.union,
      square,
      square.transform(Matrix4.rotationZ(0.7853981634).storage),
    );

    canvas.translate(size.width / 2, size.height / 2);
    canvas.drawPath(star, Paint()..color = color.withValues(alpha: 0.16));
    canvas.drawPath(
      star,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2
        ..color = color,
    );
  }

  @override
  bool shouldRepaint(_StarPainter old) => old.color != color;
}
