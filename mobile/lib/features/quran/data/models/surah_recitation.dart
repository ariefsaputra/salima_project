/// Audio satu ayat dari provider.
class AyahAudio {
  const AyahAudio({required this.ayahNumber, required this.url});

  final int ayahNumber;
  final String url;
}

/// Audio per ayat untuk satu surah dari satu qari.
class SurahRecitation {
  const SurahRecitation({required this.reciter, required this.ayahs});

  final String reciter;

  /// Berurutan menurut nomor ayat. Ayat tanpa audio tidak ada di sini.
  final List<AyahAudio> ayahs;

  factory SurahRecitation.fromJson(Map<String, dynamic> json) {
    final ayahs = [
      for (final verse in (json['verses'] as List).cast<Map<String, dynamic>>())
        if (verse['audio_url'] case final String url
            when url.startsWith('https://'))
          AyahAudio(
            ayahNumber: int.parse((verse['verse_key'] as String).split(':')[1]),
            url: url,
          ),
    ]..sort((a, b) => a.ayahNumber.compareTo(b.ayahNumber));

    return SurahRecitation(
      // Provider menulis apostrof sebagai "`".
      reciter: ((json['reciter'] as Map?)?['name'] as String? ?? '').replaceAll(
        '`',
        '\'',
      ),
      ayahs: ayahs,
    );
  }
}
