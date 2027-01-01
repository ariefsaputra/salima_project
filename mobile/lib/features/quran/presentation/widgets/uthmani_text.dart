import 'package:flutter/material.dart';

import 'mushaf_ornaments.dart';
import 'mushaf_page_view.dart';

/// Teks ayat Uthmani Hafs, dengan penanda nomor ayat berwarna emas.
class UthmaniText extends StatelessWidget {
  const UthmaniText(
    this.text, {
    super.key,
    this.ayahNumber,
    this.fontSize = 28,
    this.height = 2,
  });

  final String text;

  /// Penanda nomor ayat di akhir teks.
  final String? ayahNumber;
  final double fontSize;
  final double height;

  @override
  Widget build(BuildContext context) {
    return Text.rich(
      TextSpan(
        text: text,
        children: [
          if (ayahNumber case final number?)
            TextSpan(
              text: ' $number',
              style: const TextStyle(color: MushafColors.ayahNumber),
            ),
        ],
      ),
      textDirection: TextDirection.rtl,
      style: TextStyle(
        fontFamily: MushafFont.uthmani,
        fontSize: fontSize,
        height: height,
        color: MushafColors.ink,
      ),
    );
  }
}
