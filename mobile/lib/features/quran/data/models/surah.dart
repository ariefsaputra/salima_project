class Surah {
  const Surah({
    required this.number,
    required this.nameArabic,
    required this.nameLatin,
    required this.numberOfAyahs,
    required this.revelation,
    required this.startPage,
    this.translation = '',
  });

  final int number;
  final String nameArabic;
  final String nameLatin;
  final int numberOfAyahs;

  /// "Makkiyah" atau "Madaniyah".
  final String revelation;

  /// Halaman mushaf 604 tempat surah ini dimulai.
  final int startPage;

  /// Arti nama surah dalam bahasa Indonesia. Kosong jika backend belum
  /// mengirimnya.
  final String translation;

  factory Surah.fromJson(Map<String, dynamic> json) {
    final translated = json['translated_name'];

    return Surah(
      number: json['id'] as int,
      nameArabic: json['name_arabic'] as String,
      nameLatin: json['name_simple'] as String,
      numberOfAyahs: json['verses_count'] as int,
      revelation: switch (json['revelation_place']) {
        'makkah' => 'Makkiyah',
        'madinah' => 'Madaniyah',
        _ => '',
      },
      startPage: (json['pages'] as List).first as int,
      translation:
          translated is Map && translated['language_name'] == 'indonesian'
          ? translated['name']?.toString() ?? ''
          : '',
    );
  }

  /// "al baqarah", "Al-Baqarah", dan "albaqarah" dianggap sama. Arti nama
  /// surah juga dicari, tetapi baru dari tiga huruf.
  bool matches(String query) {
    final text = query.trim().replaceFirst(
      RegExp('^(surah|surat|سورة) +', caseSensitive: false),
      '',
    );
    if (text.isEmpty) return true;
    if (int.tryParse(text) case final wanted?) return wanted == number;

    final latin = _simplify(text);
    return (latin.isNotEmpty && _simplify(nameLatin).contains(latin)) ||
        (latin.length >= 3 && _simplify(translation).contains(latin)) ||
        nameArabic.contains(text);
  }

  static String _simplify(String text) =>
      text.toLowerCase().replaceAll(RegExp('[^a-z0-9]'), '');
}
