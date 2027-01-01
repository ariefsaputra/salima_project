/// Satu ayat beserta terjemahannya, untuk layar detail surah.
class QuranAyah {
  const QuranAyah({
    required this.surahNumber,
    required this.ayahNumber,
    required this.pageNumber,
    required this.words,
    required this.translation,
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

  factory QuranAyah.fromJson(Map<String, dynamic> json) {
    final key = (json['verse_key'] as String).split(':').map(int.parse);
    final words = (json['words'] as List).cast<Map<String, dynamic>>();
    final translations = json['translations'] as List? ?? const [];

    return QuranAyah(
      surahNumber: key.first,
      ayahNumber: key.last,
      pageNumber: (words.first['v2_page'] ?? words.first['page_number']) as int,
      words: [for (final word in words) word['text_qpc_hafs'] as String],
      translation: translations.isEmpty
          ? ''
          : _withoutFootnotes((translations.first as Map)['text'] as String),
    );
  }

  static final _footnote = RegExp(r'<sup\b[^<>]*>[^<>]*</sup>');

  /// Catatan kaki beserta spasi di depannya, jika di belakangnya sudah ada spasi
  /// atau tanda baca penutup.
  static final _spacedFootnote = RegExp(
    r'\s+(?:<sup\b[^<>]*>[^<>]*</sup>)+(?=\s|[.,;:!?)\]]|["”’](?:\W|$)|$)',
  );
  static final _strayNumber = RegExp(r'(?<=\p{L})\d+', unicode: true);

  /// Nomor catatan kaki dibuang bersama tagnya, karena isinya tidak dikirim.
  /// Spasi yang tersisa di tempat nomor itu ikut dibuang. Selain itu teksnya
  /// tidak diubah.
  ///
  /// Di 1:2 pada terjemahan King Fahad, provider mengirim tag di dalam tag dan
  /// satu nomor tanpa tag ("Tuhan3"). Karena itu tag dibuang dari yang terdalam.
  static String _withoutFootnotes(String html) {
    var text = html.replaceAll(_spacedFootnote, '');
    while (_footnote.hasMatch(text)) {
      text = text.replaceAll(_footnote, '');
    }
    return text.replaceAll(_strayNumber, '').trim();
  }
}
