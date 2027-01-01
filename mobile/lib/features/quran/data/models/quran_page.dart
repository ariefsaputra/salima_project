import 'surah.dart';

/// Satu kata, atau penanda nomor ayat, pada mushaf QCF V2.
class MushafWord {
  const MushafWord({
    required this.surahNumber,
    required this.ayahNumber,
    required this.position,
    required this.pageNumber,
    required this.lineNumber,
    required this.juzNumber,
    required this.codeV2,
    required this.text,
  });

  final int surahNumber;
  final int ayahNumber;
  final int position;
  final int pageNumber;
  final int lineNumber;
  final int juzNumber;

  /// Glyph QCF V2. Hanya bermakna dengan font milik [pageNumber].
  final String codeV2;

  /// Teks Uthmani Hafs untuk font KFGQPC.
  final String text;

  String get verseKey => '$surahNumber:$ayahNumber';

  static final _digits = RegExp(r'^[٠-٩]+$');

  /// Penanda akhir ayat, yang teksnya hanya nomor ayat.
  bool get isAyahNumber => _digits.hasMatch(text);

  static List<MushafWord> listFromVerse(Map<String, dynamic> verse) {
    final key = (verse['verse_key'] as String).split(':').map(int.parse);

    return [
      for (final word in (verse['words'] as List).cast<Map<String, dynamic>>())
        MushafWord(
          surahNumber: key.first,
          ayahNumber: key.last,
          position: word['position'] as int,
          pageNumber: (word['v2_page'] ?? word['page_number']) as int,
          lineNumber: word['line_number'] as int,
          juzNumber: verse['juz_number'] as int,
          codeV2: word['code_v2'] as String,
          text: word['text_qpc_hafs'] as String,
        ),
    ];
  }
}

/// Berkas font QCF V2 untuk satu halaman.
class MushafFontSource {
  const MushafFontSource(this.url);

  final String url;

  static MushafFontSource? fromJson(Object? json) {
    if (json is! Map || json['format'] != 'ttf') return null;
    final url = json['url'];
    if (url is! String || !url.startsWith('https://')) return null;

    return MushafFontSource(url);
  }
}

/// Isi satu respons halaman. Sebagian katanya bisa milik halaman tetangga.
class MushafPageData {
  const MushafPageData(this.words, {this.font});

  final List<MushafWord> words;
  final MushafFontSource? font;
}

sealed class MushafLine {
  const MushafLine();
}

class WordsLine extends MushafLine {
  const WordsLine(this.words);

  final List<MushafWord> words;
}

class SurahHeaderLine extends MushafLine {
  const SurahHeaderLine(this.surah);

  final Surah surah;
}

class BasmalahLine extends MushafLine {
  const BasmalahLine();
}

/// Baris yang datanya tidak dikirim backend.
class MissingLine extends MushafLine {
  const MissingLine();
}

class MushafPage {
  const MushafPage({required this.number, required this.lines, this.font});

  static const int totalPages = 604;

  final int number;
  final List<MushafLine> lines;

  /// Null jika backend belum mengirimnya.
  final MushafFontSource? font;

  /// Halaman 1 dan 2 hanya berisi 8 baris, selebihnya 15.
  static int lineCount(int page) => page <= 2 ? 8 : 15;

  Iterable<MushafWord> get words =>
      lines.whereType<WordsLine>().expand((line) => line.words);

  bool get isEmpty => words.isEmpty;

  bool get isComplete => !lines.any((line) => line is MissingLine);

  /// Menyusun halaman dari [words] milik halaman ini dan sekitarnya.
  ///
  /// Backend tidak mengirim baris judul surah dan basmalah, jadi keduanya
  /// ditempatkan pada baris kosong sebelum ayat pertama surah. Judul surah
  /// bisa berada di dasar halaman sebelumnya.
  factory MushafPage.build(
    int number,
    Iterable<MushafWord> words,
    List<Surah> surahs, {
    MushafFontSource? font,
  }) {
    final sorted = words.where((word) => word.pageNumber == number).toList()
      ..sort((a, b) {
        if (a.surahNumber != b.surahNumber) {
          return a.surahNumber.compareTo(b.surahNumber);
        }
        if (a.ayahNumber != b.ayahNumber) {
          return a.ayahNumber.compareTo(b.ayahNumber);
        }
        return a.position.compareTo(b.position);
      });
    final byNumber = {for (final surah in surahs) surah.number: surah};
    final count = lineCount(number);
    final slots = <int, MushafLine>{};

    for (final word in sorted) {
      final line = slots.putIfAbsent(word.lineNumber, () => WordsLine([]));
      (line as WordsLine).words.add(word);
    }

    List<MushafLine> opening(Surah surah) => [
      SurahHeaderLine(surah),
      // Basmalah Al-Fatihah adalah ayat 1, dan At-Taubah tanpa basmalah.
      if (surah.number != 1 && surah.number != 9) const BasmalahLine(),
    ];

    for (final word in sorted) {
      if (word.ayahNumber != 1 || word.position != 1) continue;
      final surah = byNumber[word.surahNumber];
      if (surah == null) continue;

      var line = word.lineNumber - 1;
      for (final item in opening(surah).reversed) {
        if (line >= 1) slots.putIfAbsent(line, () => item);
        line--;
      }
    }

    if (sorted.isNotEmpty) {
      final last = sorted.last;
      final next = byNumber[last.surahNumber + 1];

      if (next != null &&
          last.ayahNumber == byNumber[last.surahNumber]?.numberOfAyahs) {
        var line = last.lineNumber + 1;
        for (final item in opening(next)) {
          if (line <= count) slots.putIfAbsent(line, () => item);
          line++;
        }
      }
    }

    return MushafPage(
      number: number,
      font: font,
      lines: [
        for (var line = 1; line <= count; line++)
          slots[line] ?? const MissingLine(),
      ],
    );
  }
}
