import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/network/api_client.dart';
import '../../../../core/storage/json_cache.dart';
import '../../data/models/quran_ayah.dart';
import '../../data/models/quran_page.dart';
import '../../data/models/related_words.dart';
import '../../data/models/surah.dart';
import '../../data/models/word_detail.dart';
import '../../data/models/word_meaning.dart';
import '../../data/repositories/mushaf_font_loader.dart';
import '../../data/repositories/quran_repository.dart';
import '../widgets/mushaf_page_view.dart';
import 'translation_provider.dart';

final quranRepositoryProvider = Provider<QuranRepository>((ref) {
  return QuranRepository(
    ref.watch(apiClientProvider),
    ref.watch(jsonCacheProvider),
  );
});

final surahListProvider = AsyncNotifierProvider<SurahListNotifier, List<Surah>>(
  SurahListNotifier.new,
);

class SurahListNotifier extends AsyncNotifier<List<Surah>> {
  @override
  Future<List<Surah>> build() => ref.watch(quranRepositoryProvider).getSurahs();

  /// Melewati cache. Daftar lama tetap tampil jika server tidak terjangkau.
  Future<void> refresh() async {
    state = await AsyncValue.guard(
      () => ref.read(quranRepositoryProvider).getSurahs(forceRefresh: true),
    );
  }
}

final mushafPageProvider = FutureProvider.autoDispose.family<MushafPage, int>((
  ref,
  page,
) async {
  final repository = ref.watch(quranRepositoryProvider);
  final surahs = await ref.watch(surahListProvider.future);
  return repository.getPage(page, surahs);
});

final mushafFontLoaderProvider = Provider<MushafFontLoader>(
  (ref) => MushafFontLoader(),
);

/// Font untuk halaman yang sudah termuat. Bacaan tidak menunggu unduhan yang
/// lambat: unduhannya tetap berjalan dan dipakai saat halaman dibuka lagi.
final mushafFontProvider = FutureProvider.autoDispose.family<MushafFont, int>((
  ref,
  number,
) async {
  final loader = ref.watch(mushafFontLoaderProvider);
  final page = await ref.watch(mushafPageProvider(number).future);
  final family = await loader
      .load(number, page.font?.url)
      .timeout(const Duration(seconds: 5), onTimeout: () => null);

  return family == null ? const MushafFont.fallback() : MushafFont.qcf(family);
});

/// Ayat suatu surah per 50 ayat. Kuncinya `(surah, bagian)`.
final surahChunkProvider = FutureProvider.autoDispose
    .family<List<QuranAyah>, (int, int)>((ref, key) async {
      final repository = ref.watch(quranRepositoryProvider);
      final translation = await ref.watch(selectedTranslationProvider.future);
      return repository.getAyahs(key.$1, key.$2, translation);
    });

int ayahChunk(int ayahNumber) =>
    (ayahNumber - 1) ~/ QuranRepository.ayahsPerChunk + 1;

/// Null jika ayatnya belum ada di server.
final ayahProvider = FutureProvider.autoDispose.family<QuranAyah?, (int, int)>((
  ref,
  key,
) async {
  final (surah, ayah) = key;
  final chunk = await ref.watch(
    surahChunkProvider((surah, ayahChunk(ayah))).future,
  );
  return chunk.where((item) => item.ayahNumber == ayah).firstOrNull;
});

/// Arti per kata, dengan kunci yang sama seperti [surahChunkProvider].
final wordMeaningsProvider = FutureProvider.autoDispose
    .family<Map<int, List<WordMeaning>>, (int, int)>(
      (ref, key) =>
          ref.watch(quranRepositoryProvider).getWordMeanings(key.$1, key.$2),
      retry: (_, _) => null,
    );

/// Kata-kata satu ayat, dengan kunci `(surah, ayat)`.
final verseWordsProvider = FutureProvider.autoDispose
    .family<List<WordDetail>, (int, int)>(
      (ref, key) =>
          ref.watch(quranRepositoryProvider).getVerseWords(key.$1, key.$2),
      retry: (_, _) => null,
    );

typedef RelatedWordsKey = ({
  (int, int) verse,
  int position,
  WordMatch match,
  int page,
});

final relatedWordsProvider = FutureProvider.autoDispose
    .family<RelatedWords, RelatedWordsKey>(
      (ref, key) => ref
          .watch(quranRepositoryProvider)
          .getRelatedWords(key.verse, key.position, key.match, key.page),
      retry: (_, _) => null,
    );
