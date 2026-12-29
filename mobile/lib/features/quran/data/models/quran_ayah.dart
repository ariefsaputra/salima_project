/// Satu ayat beserta terjemahannya, untuk layar detail surah.
class QuranAyah {
  const QuranAyah({
    required this.surahNumber,
    required this.ayahNumber,
    required this.pageNumber,
    required this.text,
    required this.translation,
  });

  final int surahNumber;
  final int ayahNumber;

  /// Halaman mushaf 604 tempat ayat ini dimulai.
  final int pageNumber;

  /// Teks Uthmani Hafs, termasuk penanda nomor ayat.
  final String text;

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
      text: words.map((word) => word['text_qpc_hafs'] as String).join(' '),
      translation: translations.isEmpty
          ? ''
          : _withoutFootnotes((translations.first as Map)['text'] as String),
    );
  }

  /// Nomor catatan kaki dibuang bersama tagnya, karena isinya tidak dikirim.
  static String _withoutFootnotes(String html) =>
      html.replaceAll(RegExp(r'<sup[^>]*>.*?</sup>', dotAll: true), '').trim();
}
