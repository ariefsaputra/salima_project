import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../data/models/quran_page.dart';
import 'mushaf_ornaments.dart';

const _outOfScope = 0.3;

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

/// Cara mode hafalan menampilkan halaman. Susunan barisnya tidak berubah.
class MushafVeil {
  const MushafVeil({
    required this.hides,
    required this.isInScope,
    required this.isSurahInScope,
    required this.markOf,
    this.focus,
  });

  /// Ayat `(surah, ayat)` yang dibawa ke layar jika halamannya tidak muat.
  final (int, int)? focus;

  /// True jika kata ini ditutup.
  final bool Function(MushafWord word) hides;

  /// Kata di luar yang sedang dihafal ditampilkan samar.
  final bool Function(MushafWord word) isInScope;
  final bool Function(int surahNumber) isSurahInScope;

  /// Latar ayat.
  final Color? Function(MushafWord word) markOf;
}

class MushafPageView extends StatelessWidget {
  const MushafPageView({
    super.key,
    required this.page,
    required this.font,
    this.selectedVerse,
    this.bookmarkedVerses = const {},
    this.onVerseTap,
    this.veil,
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
  final MushafVeil? veil;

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

        final focus = veil?.focus;
        final focusLine = focus == null
            ? -1
            : page.lines.indexWhere(
                (line) =>
                    line is WordsLine &&
                    line.words.any(
                      (word) => (word.surahNumber, word.ayahNumber) == focus,
                    ),
              );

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
                    child: _ScrollTarget(
                      trigger: index == focusLine
                          ? (focus, constraints.biggest)
                          : null,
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
                          veil: veil,
                        ),
                        SurahHeaderLine(:final surah) => _faded(
                          surah.number,
                          child: SizedBox(
                            width: width,
                            height: math.min(lineHeight - 4, fontSize * 1.9),
                            child: SurahBanner(
                              surah: surah,
                              fontSize: fontSize,
                            ),
                          ),
                        ),
                        BasmalahLine() => _faded(
                          _surahAfter(index),
                          child: Basmalah(fontSize: fontSize),
                        ),
                        MissingLine() => const SizedBox.shrink(),
                      },
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _faded(int? surahNumber, {required Widget child}) => Center(
    child: Opacity(
      opacity:
          surahNumber == null || (veil?.isSurahInScope(surahNumber) ?? true)
          ? 1
          : _outOfScope,
      child: child,
    ),
  );

  /// Surah pemilik basmalah di baris [index].
  int? _surahAfter(int index) {
    for (final line in page.lines.skip(index + 1)) {
      if (line is WordsLine) return line.words.first.surahNumber;
    }
    return switch (page.lines.elementAtOrNull(index - 1)) {
      SurahHeaderLine(:final surah) => surah.number,
      _ => null,
    };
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

/// Menggulir halaman ke baris ini setiap kali [trigger] berubah. Null berarti
/// baris ini bukan tujuan.
class _ScrollTarget extends StatefulWidget {
  const _ScrollTarget({required this.trigger, required this.child});

  final Object? trigger;
  final Widget child;

  @override
  State<_ScrollTarget> createState() => _ScrollTargetState();
}

class _ScrollTargetState extends State<_ScrollTarget> {
  @override
  void initState() {
    super.initState();
    _schedule();
  }

  @override
  void didUpdateWidget(_ScrollTarget old) {
    super.didUpdateWidget(old);
    if (old.trigger != widget.trigger) _schedule();
  }

  void _schedule() {
    if (widget.trigger == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      // Bukan Scrollable.ensureVisible, yang juga membalik halaman mushaf.
      final target = context.findRenderObject();
      if (target != null) {
        Scrollable.of(context).position.ensureVisible(target);
      }
    });
  }

  @override
  Widget build(BuildContext context) => widget.child;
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
    required this.veil,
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

  final MushafVeil? veil;

  bool _isHidden(MushafWord word) => veil?.hides(word) ?? false;

  /// Kata yang ditutup tidak ikut dibacakan pembaca layar.
  String get _label {
    final parts = <String>[];
    for (final word in words) {
      if (!_isHidden(word)) {
        parts.add(word.text);
      } else if (parts.lastOrNull != '…') {
        parts.add('…');
      }
    }
    return parts.join(' ');
  }

  Color? _markOf(MushafWord word) => veil != null
      ? veil!.markOf(word)
      : word.verseKey == selectedVerse
      ? AppColors.softGold.withValues(alpha: 0.5)
      : bookmarkedVerses.contains(word.verseKey)
      ? AppColors.sage.withValues(alpha: 0.32)
      : null;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: _label,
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
            for (final (index, word) in words.indexed)
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: onVerseTap == null ? null : () => onVerseTap!(word),
                child: _isHidden(word)
                    ? _CoveredWord(width: widths[index], fontSize: fontSize)
                    : _line(
                        font.textOf(word),
                        font.family,
                        fontSize,
                        color:
                            (word.isAyahNumber
                                    ? MushafColors.ayahNumber
                                    : MushafColors.ink)
                                .withValues(
                                  alpha: veil?.isInScope(word) ?? true
                                      ? 1
                                      : _outOfScope,
                                ),
                      ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Pengganti kata yang ditutup, selebar kata aslinya.
class _CoveredWord extends StatelessWidget {
  const _CoveredWord({required this.width, required this.fontSize});

  final double width;
  final double fontSize;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: width,
    height: fontSize * 1.5,
    child: Center(
      child: Container(
        height: fontSize * 0.58,
        margin: EdgeInsets.symmetric(horizontal: fontSize * 0.08),
        decoration: BoxDecoration(
          color: const Color(0xFFCFDCCF),
          borderRadius: BorderRadius.circular(fontSize * 0.22),
        ),
      ),
    ),
  );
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
