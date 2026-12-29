import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/network/api_client.dart';
import '../../../../core/storage/json_cache.dart';
import '../../data/models/quran_page.dart';
import '../../data/models/surah.dart';
import '../../data/repositories/quran_repository.dart';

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
