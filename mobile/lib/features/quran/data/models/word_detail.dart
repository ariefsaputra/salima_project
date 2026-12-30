/// Bagian kata menurut Quranic Arabic Corpus, misalnya بِ pada بِسْمِ.
typedef WordSegment = ({String text, String label});

/// Arti, susunan, dan akar satu kata dalam ayat.
class WordDetail {
  const WordDetail({
    required this.position,
    required this.text,
    required this.transliteration,
    required this.meaning,
    required this.isMeaningHidden,
    required this.segments,
    required this.baseForm,
    required this.root,
    required this.rootWordsCount,
  });

  final int position;
  final String text;
  final String? transliteration;
  final String? meaning;

  /// Arti per kata dari provider memuat takwil, jadi backend tidak mengirimnya.
  final bool isMeaningHidden;

  /// Kosong selama susunan kata belum tersedia di server.
  final List<WordSegment> segments;

  /// Bentuk kamus, misalnya ٱسْم untuk بِسْمِ.
  final String? baseForm;

  /// Huruf akar yang dipisah spasi. Null untuk kata tanpa akar.
  final String? root;
  final int rootWordsCount;

  factory WordDetail.fromJson(Map<String, dynamic> json) {
    final root = json['root'] as Map?;

    return WordDetail(
      position: json['position'] as int,
      text: json['text'] as String,
      transliteration: json['transliteration'] as String?,
      meaning: json['meaning'] as String?,
      isMeaningHidden: json['is_meaning_hidden'] as bool,
      segments: [
        for (final segment in json['segments'] as List)
          (
            text: (segment as Map)['text'] as String,
            label: segment['label'] as String,
          ),
      ],
      baseForm: json['base_form'] as String?,
      root: root?['letters'] as String?,
      rootWordsCount: root?['words_count'] as int? ?? 0,
    );
  }
}
