import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../quran/data/models/quran_ayah.dart';
import '../../../quran/presentation/providers/quran_provider.dart';
import '../../../quran/presentation/providers/translation_provider.dart';

/// Ayat pendek yang maknanya utuh tanpa ayat sebelum atau sesudahnya. Hanya
/// nomornya yang ditulis di sini; teks dan terjemahannya dari server.
const dailyAyahs = [
  (2, 153),
  (55, 60),
  (3, 139),
  (20, 14),
  (2, 186),
  (94, 6),
  (7, 55),
  (49, 10),
  (2, 152),
  (16, 128),
  (14, 40),
  (99, 7),
  (2, 201),
  (3, 200),
  (47, 7),
  (2, 163),
  (73, 8),
  (7, 199),
  (50, 16),
  (2, 21),
  (108, 2),
];

/// Pengganti saat server belum memuat ayat hari itu. PRELIVE hanya memuat
/// surah-surah awal.
final _fallback = [
  for (final verse in dailyAyahs)
    if (verse.$1 == 2) verse,
];

/// Ayat yang sama sepanjang hari, lalu berganti besok.
(int, int) dailyVerseOf(DateTime date, List<(int, int)> verses) {
  // UTC supaya setiap hari tepat 24 jam.
  final day =
      DateTime.utc(date.year, date.month, date.day).millisecondsSinceEpoch ~/
      Duration.millisecondsPerDay;
  return verses[day % verses.length];
}

/// Null jika server belum memuat ayatnya maupun penggantinya.
final dailyAyahProvider = FutureProvider<QuranAyah?>((ref) async {
  final today = DateTime.now();
  final repository = ref.watch(quranRepositoryProvider);
  final translation = await ref.watch(selectedTranslationProvider.future);

  Future<QuranAyah?> load((int, int) verse) async {
    final (surah, number) = verse;
    final ayahs = await repository.getAyahs(
      surah,
      ayahChunk(number),
      translation,
    );
    return ayahs.where((ayah) => ayah.ayahNumber == number).firstOrNull;
  }

  return await load(dailyVerseOf(today, dailyAyahs)) ??
      await load(dailyVerseOf(today, _fallback));
});
