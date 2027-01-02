/// Kesamaan dengan kata yang diketuk, sesuai parameter `match` di backend.
enum WordMatch {
  root('Kata yang seakar'),
  form('Kata yang sama');

  const WordMatch(this.label);

  final String label;
}

/// Sebagian daftar kata yang seakar atau sebentuk dengan satu kata.
class RelatedWords {
  const RelatedWords({required this.counts, required this.words});

  static const perPage = 50;

  /// Banyaknya kata di seluruh Al-Qur'an, bukan hanya di bagian ini.
  final Map<WordMatch, int> counts;
  final List<RelatedWord> words;

  factory RelatedWords.fromJson(Map<String, dynamic> json) => RelatedWords(
    counts: {
      for (final match in WordMatch.values)
        match: (json['counts'] as Map)[match.name] as int,
    },
    words: [
      for (final word in json['words'] as List)
        RelatedWord.fromJson(word as Map<String, dynamic>),
    ],
  );
}

class RelatedWord {
  const RelatedWord({
    required this.surahNumber,
    required this.ayahNumber,
    required this.pageNumber,
    required this.text,
    required this.meaning,
    required this.isMeaningHidden,
  });

  final int surahNumber;
  final int ayahNumber;

  /// Halaman dan teks null selama belum disinkronkan di server.
  final int? pageNumber;
  final String? text;
  final String? meaning;

  /// Arti per kata dari provider memuat takwil, jadi backend tidak mengirimnya.
  final bool isMeaningHidden;

  factory RelatedWord.fromJson(Map<String, dynamic> json) => RelatedWord(
    surahNumber: json['chapter_id'] as int,
    ayahNumber: json['verse_number'] as int,
    pageNumber: json['page_number'] as int?,
    text: json['text'] as String?,
    meaning: json['meaning'] as String?,
    isMeaningHidden: json['is_meaning_hidden'] as bool,
  );
}
