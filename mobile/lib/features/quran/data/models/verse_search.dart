import 'indonesian_translation.dart';
import 'translation_revision.dart';

/// Satu permintaan pencarian ayat.
typedef VerseSearchRequest = ({
  String query,
  int translationId,
  int? surahNumber,
  int page,
});

/// Bahasa terjemahan di indeks pencarian backend (`search_translations`).
enum SearchTranslation {
  /// Memakai [IndonesianTranslation] pilihan pengguna.
  indonesian(null, 'Indonesia'),
  malay(39, 'Melayu'),
  english(85, 'Inggris');

  const SearchTranslation(this.id, this.label);

  final int? id;
  final String label;
}

/// Satu halaman hasil pencarian.
class VerseSearchResult {
  const VerseSearchResult({
    required this.query,
    required this.isVerseKey,
    required this.verses,
    required this.page,
    required this.totalPages,
    required this.totalVerses,
    required this.indexedSurahs,
    required this.isIndexComplete,
  });

  static const perPage = 10;

  final String query;

  /// Pencarian berupa nomor ayat seperti "2:255", bukan kata.
  final bool isVerseKey;
  final List<FoundVerse> verses;
  final int page;
  final int totalPages;
  final int totalVerses;

  /// Selama indeks server belum lengkap, hasil kosong tidak berarti ayatnya
  /// tidak ada.
  final int indexedSurahs;
  final bool isIndexComplete;

  factory VerseSearchResult.fromJson(Map<String, dynamic> json) {
    final pagination = json['pagination'] as Map<String, dynamic>;
    final index = json['index'] as Map<String, dynamic>;

    return VerseSearchResult(
      query: json['query'] as String,
      isVerseKey: json['match_type'] == 'verse_key',
      verses: [
        for (final verse in json['verses'] as List)
          FoundVerse.fromJson(verse as Map<String, dynamic>),
      ],
      page: pagination['current_page'] as int,
      totalPages: pagination['total_pages'] as int,
      totalVerses: pagination['total_records'] as int,
      indexedSurahs: index['synced_chapters_count'] as int,
      isIndexComplete: index['sync_status'] == 'complete',
    );
  }
}

class FoundVerse {
  const FoundVerse({
    required this.surahNumber,
    required this.ayahNumber,
    required this.pageNumber,
    required this.text,
    required this.translation,
    this.remark,
  });

  final int surahNumber;
  final int ayahNumber;

  /// Halaman mushaf 604. Null jika belum diketahui server.
  final int? pageNumber;

  /// Teks Uthmani Hafs, termasuk penanda nomor ayat.
  final String text;
  final String translation;

  /// Sumber atau catatan khusus ayat ini, lihat [TranslationRevision].
  final String? remark;

  factory FoundVerse.fromJson(Map<String, dynamic> json) {
    final translation = json['translation'] as Map<String, dynamic>?;
    final revision = TranslationRevision.of(translation);

    return FoundVerse(
      surahNumber: json['chapter_id'] as int,
      ayahNumber: json['verse_number'] as int,
      pageNumber: json['page_number'] as int?,
      text: json['text_qpc_hafs'] as String,
      translation: revision?.text ?? translation?['text'] as String? ?? '',
      remark: revision?.remark,
    );
  }
}
