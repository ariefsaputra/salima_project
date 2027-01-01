import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../data/models/quran_page.dart';
import 'mushaf_ornaments.dart';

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
        line is WordsLine ? _measure(line.words, font) : const <double>[],
    ];
    final lengths = [for (final line in widths) _length(line, font)];
    final widest = lengths.reduce(math.max);

    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final available = constraints.maxHeight / page.lines.length;
        final fontSize = math.min(
          widest > 0 ? width / widest : 24.0,
          // Halaman 1 dan 2 berbaris pendek; jangan sampai terlalu besar.
          width / 12,
        );
        // Jarak baris terkecil mengikuti mushaf cetak. Di layar pendek atau
        // lanskap, halaman digulir ke bawah.
        final lineHeight = available.clamp(fontSize * 1.7, fontSize * 2.6);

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
                        widths: [
                          for (final width in widths[index]) width * fontSize,
                        ],
                        font: font,
                        fontSize: fontSize,
                        gap:
                            page.number > 2 &&
                                lengths[index] >= widest * _justifyFrom
                            ? null
                            : _gapOf(font) * fontSize,
                        selectedVerse: selectedVerse,
                        bookmarkedVerses: bookmarkedVerses,
                        onVerseTap: onVerseTap,
                      ),
                      SurahHeaderLine(:final surah) => Center(
                        child: SizedBox(
                          width: width,
                          height: math.min(lineHeight - 4, fontSize * 1.9),
                          child: SurahBanner(surah: surah, fontSize: fontSize),
                        ),
                      ),
                      BasmalahLine() => Center(
                        child: Basmalah(fontSize: fontSize),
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

  static double _gapOf(MushafFont font) => font.isQcf ? 0 : _wordGap;

  /// Panjang baris jika ukuran hurufnya 1.
  static double _length(List<double> widths, MushafFont font) {
    if (widths.isEmpty) return 0;
    final words = widths.reduce((a, b) => a + b);

    // Ruang kecil agar pembulatan lebar tidak membuat baris meluap.
    return (words + (widths.length - 1) * _gapOf(font)) * 1.01;
  }

  /// Lebar setiap kata jika ukuran hurufnya 1.
  static List<double> _measure(List<MushafWord> words, MushafFont font) {
    const size = 100.0;

    return [
      for (final word in words)
        () {
          final painter = TextPainter(
            text: TextSpan(
              text: font.textOf(word),
              style: TextStyle(fontFamily: font.family, fontSize: size),
            ),
            textDirection: TextDirection.rtl,
            maxLines: 1,
          )..layout();
          final width = painter.width / size;
          painter.dispose();
          return width;
        }(),
    ];
  }
}

/// Basmalah dari Al-Fatihah ayat 1, dengan font halaman 1 yang selalu ada di
/// aplikasi, supaya tulisannya sama dengan ayat-ayat di mushaf.
class Basmalah extends StatelessWidget {
  const Basmalah({super.key, required this.fontSize});

  final double fontSize;

  static const _glyphs = 'ﱁﱂﱃﱄ';
  static const _font = 'QcfPage1';

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: MushafPageView.basmalah,
      excludeSemantics: true,
      child: _line(_glyphs, _font, fontSize),
    );
  }
}

Widget _line(
  String text,
  String family,
  double fontSize, {
  Color color = MushafColors.ink,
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
    required this.widths,
    required this.font,
    required this.fontSize,
    required this.gap,
    required this.selectedVerse,
    required this.bookmarkedVerses,
    required this.onVerseTap,
  });

  final List<MushafWord> words;

  /// Lebar tiap kata di [words].
  final List<double> widths;
  final MushafFont font;
  final double fontSize;

  /// Jarak antarkata, atau null jika baris direntangkan selebar halaman.
  final double? gap;
  final String? selectedVerse;
  final Set<String> bookmarkedVerses;
  final ValueChanged<MushafWord>? onVerseTap;

  Color? _markOf(MushafWord word) => word.verseKey == selectedVerse
      ? AppColors.softGold.withValues(alpha: 0.5)
      : bookmarkedVerses.contains(word.verseKey)
      ? AppColors.sage.withValues(alpha: 0.32)
      : null;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: words.map((word) => word.text).join(' '),
      textDirection: TextDirection.rtl,
      excludeSemantics: true,
      child: CustomPaint(
        painter: _MarkPainter(
          verses: [for (final word in words) word.verseKey],
          marks: [for (final word in words) _markOf(word)],
          widths: widths,
          gap: gap,
        ),
        child: Row(
          textDirection: TextDirection.rtl,
          mainAxisAlignment: gap == null
              ? MainAxisAlignment.spaceBetween
              : MainAxisAlignment.center,
          spacing: gap ?? 0,
          children: [
            for (final word in words)
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: onVerseTap == null ? null : () => onVerseTap!(word),
                child: _line(
                  font.textOf(word),
                  font.family,
                  fontSize,
                  color: word.isAyahNumber
                      ? MushafColors.ayahNumber
                      : MushafColors.ink,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Latar ayat yang ditandai: satu bidang utuh per ayat, termasuk di sela kata.
class _MarkPainter extends CustomPainter {
  const _MarkPainter({
    required this.verses,
    required this.marks,
    required this.widths,
    required this.gap,
  });

  final List<String> verses;
  final List<Color?> marks;
  final List<double> widths;
  final double? gap;

  @override
  void paint(Canvas canvas, Size size) {
    if (marks.every((mark) => mark == null)) return;

    final words = widths.reduce((a, b) => a + b);
    final gaps = widths.length - 1;
    final space = gap ?? (gaps == 0 ? 0.0 : (size.width - words) / gaps);
    var right = gap == null
        ? size.width
        : (size.width + words + space * gaps) / 2;

    for (var start = 0; start < widths.length;) {
      var end = start;
      var left = right - widths[start];
      while (end + 1 < widths.length && verses[end + 1] == verses[start]) {
        end++;
        left -= space + widths[end];
      }

      if (marks[start] case final color?) {
        canvas.drawRRect(
          RRect.fromLTRBR(
            left - 2,
            1.5,
            right + 2,
            size.height - 1.5,
            const Radius.circular(7),
          ),
          Paint()..color = color,
        );
      }
      right = left - space;
      start = end + 1;
    }
  }

  @override
  bool shouldRepaint(_MarkPainter old) =>
      !listEquals(old.marks, marks) ||
      !listEquals(old.verses, verses) ||
      !listEquals(old.widths, widths) ||
      old.gap != gap;
}
