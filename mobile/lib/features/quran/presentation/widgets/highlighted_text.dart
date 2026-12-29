import 'package:flutter/material.dart';

import '../../../../core/theme/app_palette.dart';

/// Teks dengan latar membulat di belakang bagian yang disorot.
///
/// Latar digambar terpisah, sehingga teks Arab tetap satu untaian dan bentuk
/// sambungan hurufnya tidak berubah.
class HighlightedText extends StatelessWidget {
  const HighlightedText(
    this.text, {
    super.key,
    required this.ranges,
    required this.style,
    this.textDirection = TextDirection.ltr,
    this.maxLines,
  });

  final String text;
  final List<(int, int)> ranges;
  final TextStyle style;
  final TextDirection textDirection;
  final int? maxLines;

  @override
  Widget build(BuildContext context) {
    final merged = DefaultTextStyle.of(context).style.merge(style);
    final scaler = MediaQuery.textScalerOf(context);
    final color = AppPalette.of(context).highlight;

    return LayoutBuilder(
      builder: (context, constraints) {
        TextPainter layout(String text) => TextPainter(
          text: TextSpan(text: text, style: merged),
          textDirection: textDirection,
          textScaler: scaler,
          maxLines: maxLines,
        )..layout(maxWidth: constraints.maxWidth);

        final shown = _fit((text) {
          final painter = layout(text);
          final fits = !painter.didExceedMaxLines;
          painter.dispose();
          return fits;
        });

        return CustomPaint(
          painter: _HighlightPainter(
            text: shown,
            // Teks yang dipotong hanya kehilangan bagian akhirnya.
            ranges: [
              for (final range in ranges)
                if (range.$2 <= shown.length) range,
            ],
            color: color,
            layout: layout,
          ),
          child: RichText(
            text: TextSpan(text: shown, style: merged),
            textDirection: textDirection,
            textScaler: scaler,
          ),
        );
      },
    );
  }

  /// Memotong di antara kata. Elipsis bawaan Flutter dapat memotong di tengah
  /// kata, yang tidak boleh terjadi pada teks Al-Qur'an.
  String _fit(bool Function(String text) fits) {
    if (maxLines == null || fits(text)) return text;

    final cuts = [for (final space in ' '.allMatches(text)) space.start];
    var low = 0;
    var high = cuts.length;
    while (low < high) {
      final middle = (low + high) ~/ 2;
      if (fits('${text.substring(0, cuts[middle])} …')) {
        low = middle + 1;
      } else {
        high = middle;
      }
    }
    return low == 0 ? '…' : '${text.substring(0, cuts[low - 1])} …';
  }
}

class _HighlightPainter extends CustomPainter {
  const _HighlightPainter({
    required this.text,
    required this.ranges,
    required this.color,
    required this.layout,
  });

  final String text;
  final List<(int, int)> ranges;
  final Color color;
  final TextPainter Function(String text) layout;

  @override
  void paint(Canvas canvas, Size size) {
    if (ranges.isEmpty) return;

    final painter = layout(text);
    // Teks kanan-ke-kiri bisa lebih sempit daripada kotaknya.
    final shift = painter.textDirection == TextDirection.rtl
        ? size.width - painter.width
        : 0.0;
    final paint = Paint()..color = color;

    for (final (start, end) in ranges) {
      final boxes = painter.getBoxesForSelection(
        TextSelection(baseOffset: start, extentOffset: end),
      );
      for (final box in boxes) {
        canvas.drawRRect(
          RRect.fromLTRBR(
            box.left + shift - 2,
            box.top,
            box.right + shift + 2,
            box.bottom,
            const Radius.circular(5),
          ),
          paint,
        );
      }
    }
    painter.dispose();
  }

  // [layout] selalu baru, dan bisa berarti lebar atau ukuran huruf berubah.
  @override
  bool shouldRepaint(_HighlightPainter old) => true;
}
