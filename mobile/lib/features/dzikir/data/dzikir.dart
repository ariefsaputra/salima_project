/// Kumpulan bacaan, misalnya Dzikir Pagi atau Doa Bepergian.
class DzikirCollection {
  const DzikirCollection({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.isDoa,
    required this.readings,
  });

  final String id;
  final String title;
  final String subtitle;

  /// Tampil di tab Doa, bukan tab Dzikir.
  final bool isDoa;
  final List<DzikirReading> readings;

  static List<DzikirCollection> listFromJson(Map<String, dynamic> json) {
    final hadiths = (json['hadiths'] as Map<String, dynamic>).map(
      (id, value) =>
          MapEntry(id, Hadith.fromJson(id, value as Map<String, dynamic>)),
    );

    return [
      for (final item
          in (json['collections'] as List).cast<Map<String, dynamic>>())
        DzikirCollection(
          id: item['id'] as String,
          title: item['title'] as String,
          subtitle: item['subtitle'] as String,
          isDoa: item['doa'] as bool,
          readings: [
            for (final reading
                in (item['readings'] as List).cast<Map<String, dynamic>>())
              DzikirReading.fromJson(reading, hadiths),
          ],
        ),
    ];
  }
}

/// Satu bacaan: lafaz dari hadis, atau ayat Al-Qur'an.
class DzikirReading {
  const DzikirReading({
    required this.title,
    this.practice,
    this.arabic,
    this.latin,
    this.translation,
    this.verses = const [],
    this.counters = const [],
    this.hadith,
  });

  final String title;

  /// Cara membaca. Seperti [arabic], [latin], dan [translation], ini potongan
  /// persis dari sumbernya.
  final String? practice;
  final String? arabic;
  final String? latin;
  final String? translation;

  /// Ayat yang dibaca. Teksnya diambil dari data Al-Qur'an aplikasi.
  final List<VerseRange> verses;

  /// Bacaan yang diulang beserta jumlah yang disebut hadisnya.
  final List<(String, int)> counters;

  /// Kosong untuk doa yang dikutip langsung dari Al-Qur'an.
  final Hadith? hadith;

  factory DzikirReading.fromJson(
    Map<String, dynamic> json,
    Map<String, Hadith> hadiths,
  ) {
    final hadith = json['hadith'] as String?;

    return DzikirReading(
      title: json['title'] as String,
      practice: json['practice'] as String?,
      arabic: json['arabic'] as String?,
      latin: json['latin'] as String?,
      translation: json['translation'] as String?,
      verses: [
        for (final range in json['verses'] as List? ?? const [])
          VerseRange.parse(range as String),
      ],
      counters: [
        for (final counter in json['counters'] as List? ?? const [])
          ((counter as List)[0] as String, counter[1] as int),
      ],
      hadith: hadith == null ? null : hadiths[hadith]!,
    );
  }
}

/// Rentang ayat dalam satu surah, ditulis `2:285-286` atau `2:201`.
class VerseRange {
  const VerseRange(this.surah, this.first, this.last);

  final int surah;
  final int first;
  final int last;

  factory VerseRange.parse(String text) {
    final [surah, ayahs] = text.split(':');
    final numbers = ayahs.split('-').map(int.parse).toList();
    return VerseRange(int.parse(surah), numbers.first, numbers.last);
  }

  Iterable<(int, int)> get keys sync* {
    for (var ayah = first; ayah <= last; ayah++) {
      yield (surah, ayah);
    }
  }

  @override
  String toString() => first == last ? '$surah:$first' : '$surah:$first-$last';
}

/// Hadis dari HadeethEnc.com, disimpan utuh tanpa perubahan.
class Hadith {
  const Hadith({
    required this.id,
    required this.arabic,
    required this.translation,
    required this.grade,
    required this.attribution,
  });

  final String id;
  final String arabic;

  /// Null jika sumbernya belum menerjemahkan hadis ini.
  final String? translation;

  /// Derajat hadis, misalnya "Hadis sahih".
  final String grade;

  /// Perawi, misalnya "Muttafaq 'alaih".
  final String attribution;

  String get url =>
      'hadeethenc.com/${translation == null ? 'ar' : 'id'}/browse/hadith/$id';

  factory Hadith.fromJson(String id, Map<String, dynamic> json) => Hadith(
    id: id,
    arabic: json['arabic'] as String,
    translation: json['translation'] as String?,
    grade: json['grade'] as String,
    attribution: json['attribution'] as String,
  );
}
