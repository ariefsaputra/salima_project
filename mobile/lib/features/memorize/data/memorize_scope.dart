import '../../quran/data/models/quran_page.dart';
import '../../quran/data/models/surah.dart';

/// Seberapa banyak tulisan yang terlihat.
enum MemorizeLevel {
  full('Lengkap'),
  firstWords('Kata awal'),
  firstAyah('Ayat awal'),
  hidden('Tertutup');

  const MemorizeLevel(this.label);

  final String label;
}

/// Ayat `(surah, ayat)`.
typedef Verse = (int, int);

extension MushafWordVerse on MushafWord {
  Verse get verse => (surahNumber, ayahNumber);
}

/// Bagian yang sedang dihafal: satu halaman, satu surah, atau beberapa ayat.
class MemorizeScope {
  /// Mengikuti halaman yang terbuka.
  const MemorizeScope.page() : surah = null, first = 1, last = null;

  const MemorizeScope.surah(Surah this.surah) : first = 1, last = null;

  const MemorizeScope.verses(Surah this.surah, this.first, int this.last);

  /// Null jika yang dihafal satu halaman.
  final Surah? surah;
  final int first;

  /// Null jika sampai akhir surah.
  final int? last;

  bool get isPage => surah == null;
  bool get isPortion => last != null;

  bool contains(Verse verse) {
    final surah = this.surah;
    if (surah == null) return true;
    return verse.$1 == surah.number &&
        verse.$2 >= first &&
        verse.$2 <= (last ?? surah.numberOfAyahs);
  }

  bool containsSurah(int number) => surah == null || surah!.number == number;

  /// Semua ayat yang dihafal, berurutan. [page] adalah halaman yang terbuka.
  List<Verse> versesOn(MushafPage? page) {
    final surah = this.surah;
    if (surah == null) {
      return {
        for (final word in page?.words ?? const <MushafWord>[]) word.verse,
      }.toList();
    }
    return [
      for (var ayah = first; ayah <= (last ?? surah.numberOfAyahs); ayah++)
        (surah.number, ayah),
    ];
  }

  /// Ayat pertama yang dihafal di [page]. Yang berawal di halaman ini
  /// didahulukan daripada sambungan dari halaman sebelumnya.
  Verse? firstOn(MushafPage page) {
    final words = page.words.where((word) => contains(word.verse));
    return (words.where((word) => word.position == 1).firstOrNull ??
            words.firstOrNull)
        ?.verse;
  }

  @override
  bool operator ==(Object other) =>
      other is MemorizeScope &&
      other.surah?.number == surah?.number &&
      other.first == first &&
      other.last == last;

  @override
  int get hashCode => Object.hash(surah?.number, first, last);
}

/// Apakah [word] ditutup pada [level]. Nomor ayat selalu terlihat.
bool isWordHidden(
  MushafWord word, {
  required MemorizeLevel level,
  required MemorizeScope scope,
  required int hintWords,
  required Verse? firstVerse,
  required Set<Verse> opened,
}) {
  if (word.isAyahNumber ||
      !scope.contains(word.verse) ||
      opened.contains(word.verse)) {
    return false;
  }
  return switch (level) {
    MemorizeLevel.full => false,
    MemorizeLevel.firstWords => word.position > hintWords,
    MemorizeLevel.firstAyah => word.verse != firstVerse,
    MemorizeLevel.hidden => true,
  };
}
