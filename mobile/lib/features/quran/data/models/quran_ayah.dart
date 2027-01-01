import 'translation_revision.dart';

/// Satu ayat beserta terjemahannya, untuk layar detail surah.
class QuranAyah {
  const QuranAyah({
    required this.surahNumber,
    required this.ayahNumber,
    required this.pageNumber,
    required this.words,
    required this.translation,
    this.remark,
  });

  final int surahNumber;
  final int ayahNumber;

  /// Halaman mushaf 604 tempat ayat ini dimulai.
  final int pageNumber;

  /// Kata dalam teks Uthmani Hafs. Yang terakhir adalah penanda nomor ayat.
  final List<String> words;

  String get text => words.join(' ');

  /// Kosong jika backend tidak mengirim terjemahan.
  final String translation;

  /// Sumber atau catatan khusus ayat ini, lihat [TranslationRevision].
  final String? remark;

  factory QuranAyah.fromJson(Map<String, dynamic> json) {
    final key = (json['verse_key'] as String).split(':').map(int.parse);
    final words = (json['words'] as List).cast<Map<String, dynamic>>();
    final translation =
        (json['translations'] as List?)?.firstOrNull as Map<String, dynamic>?;
    final revision = TranslationRevision.of(translation);

    return QuranAyah(
      surahNumber: key.first,
      ayahNumber: key.last,
      pageNumber: (words.first['v2_page'] ?? words.first['page_number']) as int,
      words: [for (final word in words) word['text_qpc_hafs'] as String],
      translation:
          revision?.text ??
          _withoutFootnotes(translation?['text'] as String? ?? ''),
      remark: revision?.remark,
    );
  }

  static final _footnote = RegExp(r'<sup\b[^<>]*>[^<>]*</sup>');
  static final _strayNumber = RegExp(r'(?<=\p{L})\d+', unicode: true);

  /// Nomor catatan kaki dibuang bersama tagnya, karena isinya tidak dikirim.
  /// Selain itu teksnya tidak diubah.
  ///
  /// Di 1:2 pada terjemahan King Fahad, provider mengirim tag di dalam tag dan
  /// satu nomor tanpa tag ("Tuhan3"). Karena itu tag dibuang dari yang terdalam.
  static String _withoutFootnotes(String html) {
    var text = html;
    while (_footnote.hasMatch(text)) {
      text = text.replaceAll(_footnote, '');
    }
    return text.replaceAll(_strayNumber, '').trim();
  }
}
