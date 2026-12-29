import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../data/models/quran_page.dart';
import '../../data/models/surah.dart';

/// Font yang dipakai untuk satu halaman mushaf.
class MushafFont {
  /// [family] harus font QCF V2 milik halaman yang ditampilkan: glyph yang sama
  /// menghasilkan kata lain di font halaman lain.
  const MushafFont.qcf(this.family) : isQcf = true;

  /// Teks Uthmani Hafs dengan susunan baris yang sama, selama font halamannya
  /// belum ada.
  const MushafFont.fallback() : family = uthmani, isQcf = false;

  static const uthmani = 'UthmanicHafs';

  final String family;
  final bool isQcf;

  String textOf(MushafWord word) => isQcf ? word.codeV2 : word.text;
}

class MushafPageView extends StatelessWidget {
  const MushafPageView({
    super.key,
    required this.page,
    required this.font,
    this.selectedVerse,
    this.bookmarkedVerses = const {},
    this.onVerseTap,
  });

  static const basmalah = 'بِسۡمِ ٱللَّهِ ٱلرَّحۡمَٰنِ ٱلرَّحِيمِ';

  /// Jarak minimum antarkata, relatif terhadap ukuran huruf.
  static const _wordGap = 0.18;

  /// Baris yang lebih pendek dari ini adalah baris penutup surah, sehingga
  /// ditaruh di tengah dan tidak direntangkan.
  static const _justifyFrom = 0.7;

  final MushafPage page;
  final MushafFont font;
  final String? selectedVerse;
  final Set<String> bookmarkedVerses;
  final ValueChanged<MushafWord>? onVerseTap;

  @override
  Widget build(BuildContext context) {
    final widths = [
      for (final line in page.lines)
        line is WordsLine ? _measure(line.words, font) : 0.0,
    ];
    final widest = widths.reduce(math.max);

    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final available = constraints.maxHeight / page.lines.length;
        final fontSize = math.min(
          widest > 0 ? width / widest : 24.0,
          // Halaman 1 dan 2 berbaris pendek; jangan sampai terlalu besar.
          width / 13,
        );
        // Di layar pendek atau lanskap, halaman digulir ke bawah.
        final lineHeight = available.clamp(fontSize * 1.9, fontSize * 2.6);

        return SingleChildScrollView(
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: constraints.maxHeight),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                for (final (index, line) in page.lines.indexed)
                  SizedBox(
                    height: lineHeight,
                    width: width,
                    child: switch (line) {
                      WordsLine(:final words) => _WordsRow(
                        words: words,
                        font: font,
                        fontSize: fontSize,
                        justify:
                            page.number > 2 &&
                            widths[index] >= widest * _justifyFrom,
                        gap: font.isQcf ? 0 : fontSize * _wordGap,
                        selectedVerse: selectedVerse,
                        bookmarkedVerses: bookmarkedVerses,
                        onVerseTap: onVerseTap,
                      ),
                      SurahHeaderLine(:final surah) => _SurahHeader(
                        surah: surah,
                        fontSize: fontSize,
                      ),
                      BasmalahLine() => Center(
                        child: _line(basmalah, MushafFont.uthmani, fontSize),
                      ),
                      MissingLine() => const SizedBox.shrink(),
                    },
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  /// Lebar baris jika ukuran hurufnya 1.
  static double _measure(List<MushafWord> words, MushafFont font) {
    const size = 100.0;
    var width = font.isQcf ? 0.0 : (words.length - 1) * _wordGap * size;

    for (final word in words) {
      final painter = TextPainter(
        text: TextSpan(
          text: font.textOf(word),
          style: TextStyle(fontFamily: font.family, fontSize: size),
        ),
        textDirection: TextDirection.rtl,
        maxLines: 1,
      )..layout();
      width += painter.width;
      painter.dispose();
    }

    // Ruang kecil agar pembulatan lebar tidak membuat baris meluap.
    return width / size * 1.01;
  }
}

Widget _line(
  String text,
  String family,
  double fontSize, {
  Color color = AppColors.textPrimary,
}) {
  return Text(
    text,
    textDirection: TextDirection.rtl,
    maxLines: 1,
    softWrap: false,
    overflow: TextOverflow.visible,
    // Ukuran mengikuti lebar halaman, bukan setelan huruf sistem, supaya
    // susunan barisnya tetap.
    textScaler: TextScaler.noScaling,
    style: TextStyle(fontFamily: family, fontSize: fontSize, color: color),
  );
}

class _WordsRow extends StatelessWidget {
  const _WordsRow({
    required this.words,
    required this.font,
    required this.fontSize,
    required this.justify,
    required this.gap,
    required this.selectedVerse,
    required this.bookmarkedVerses,
    required this.onVerseTap,
  });

  final List<MushafWord> words;
  final MushafFont font;
  final double fontSize;
  final bool justify;
  final double gap;
  final String? selectedVerse;
  final Set<String> bookmarkedVerses;
  final ValueChanged<MushafWord>? onVerseTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: words.map((word) => word.text).join(' '),
      textDirection: TextDirection.rtl,
      excludeSemantics: true,
      child: Row(
        textDirection: TextDirection.rtl,
        mainAxisAlignment: justify
            ? MainAxisAlignment.spaceBetween
            : MainAxisAlignment.center,
        spacing: gap,
        children: [
          for (final word in words)
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: onVerseTap == null ? null : () => onVerseTap!(word),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: word.verseKey == selectedVerse
                      ? AppColors.softGold.withValues(alpha: 0.45)
                      : bookmarkedVerses.contains(word.verseKey)
                      ? AppColors.sage.withValues(alpha: 0.3)
                      : null,
                ),
                child: _line(font.textOf(word), font.family, fontSize),
              ),
            ),
        ],
      ),
    );
  }
}

class _SurahHeader extends StatelessWidget {
  const _SurahHeader({required this.surah, required this.fontSize});

  final Surah surah;
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 3),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: AppColors.sage.withValues(alpha: 0.22),
        border: Border.all(color: AppColors.softGold, width: 1.5),
        borderRadius: BorderRadius.circular(8),
      ),
      child: FittedBox(
        child: _line(
          'سورة ${surah.nameArabic}',
          AppTypography.arabicFont,
          fontSize * 0.85,
          color: AppColors.forestGreen,
        ),
      ),
    );
  }
}
