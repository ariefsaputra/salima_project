/// Kitab tafsir yang ditawarkan backend.
class TafsirKitab {
  const TafsirKitab({
    required this.id,
    required this.name,
    required this.author,
    required this.language,
    required this.source,
  });

  final String id;
  final String name;
  final String author;

  /// Kode ISO, misalnya `id`.
  final String language;

  /// Penyedia isinya, misalnya "QuranEnc.com".
  final String source;

  bool get isArabic => language == 'ar';

  String get languageLabel => switch (language) {
    'id' => 'Bahasa Indonesia',
    'en' => 'Bahasa Inggris',
    'ar' => 'Bahasa Arab',
    _ => language,
  };

  factory TafsirKitab.fromJson(Map<String, dynamic> json) => TafsirKitab(
    id: json['id'] as String,
    name: json['name'] as String,
    author: json['author'] as String,
    language: json['language'] as String,
    source: (json['source'] as Map)['name'] as String,
  );
}

enum TafsirBlockType { heading, paragraph, quote, listItem }

class TafsirBlock {
  const TafsirBlock(this.type, this.text, {this.marker = '', this.depth = 0});

  final TafsirBlockType type;
  final String text;

  /// Tanda di depan butir daftar, misalnya "1." atau "•".
  final String marker;

  /// Kedalaman butir di dalam daftar bertingkat, mulai dari 0.
  final int depth;

  static Iterable<TafsirBlock> listFromJson(
    Map<String, dynamic> json, {
    int depth = 0,
  }) sync* {
    if (json['type'] != 'list') {
      yield TafsirBlock(switch (json['type']) {
        'heading' => TafsirBlockType.heading,
        'blockquote' => TafsirBlockType.quote,
        _ => TafsirBlockType.paragraph,
      }, json['text'] as String);
      return;
    }

    for (final (index, item) in (json['items'] as List).indexed) {
      yield TafsirBlock(
        TafsirBlockType.listItem,
        (item as Map)['text'] as String,
        marker: json['ordered'] == true ? '${index + 1}.' : '•',
        depth: depth,
      );
      for (final child in item['children'] as List) {
        yield* listFromJson(child as Map<String, dynamic>, depth: depth + 1);
      }
    }
  }
}

/// Tafsir satu ayat, atau beberapa ayat yang dibahas bersama.
class Tafsir {
  const Tafsir({
    required this.kitab,
    required this.firstAyah,
    required this.lastAyah,
    required this.blocks,
    this.footnotes = '',
    this.version = '',
  });

  final TafsirKitab kitab;
  final int firstAyah;
  final int lastAyah;
  final List<TafsirBlock> blocks;
  final String footnotes;

  /// Nomor versi dari penyedia. Kosong jika penyedia tidak memberikannya.
  final String version;

  bool get coversManyAyahs => firstAyah != lastAyah;

  String get ayahLabel =>
      coversManyAyahs ? 'Ayat $firstAyah–$lastAyah' : 'Ayat $firstAyah';

  factory Tafsir.fromJson(Map<String, dynamic> json) {
    final covers = json['covers'] as Map;

    return Tafsir(
      kitab: TafsirKitab.fromJson(json['kitab'] as Map<String, dynamic>),
      firstAyah: covers['from'] as int,
      lastAyah: covers['to'] as int,
      blocks: [
        for (final block in json['blocks'] as List)
          ...TafsirBlock.listFromJson(block as Map<String, dynamic>),
      ],
      footnotes: json['footnotes'] as String? ?? '',
      version: json['version'] as String? ?? '',
    );
  }
}
