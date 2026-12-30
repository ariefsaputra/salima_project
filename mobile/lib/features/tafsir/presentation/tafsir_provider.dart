import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../quran/data/models/tafsir.dart';
import '../../quran/presentation/providers/quran_provider.dart';

/// Percobaan ulang otomatis dimatikan di semua provider yang memanggil server:
/// selama itu layar hanya memuat, padahal pesan dan tombolnya sudah ada.
Duration? _noRetry(int _, Object _) => null;

final tafsirKitabsProvider = FutureProvider<List<TafsirKitab>>(
  (ref) => ref.watch(quranRepositoryProvider).getTafsirKitabs(),
  retry: _noRetry,
);

/// Kitab yang dipilih pengguna, atau kitab pertama dari backend.
final tafsirKitabProvider = FutureProvider<TafsirKitab>((ref) async {
  final kitabs = await ref.watch(tafsirKitabsProvider.future);
  final chosen = await ref.watch(chosenKitabProvider.future);
  return kitabs.firstWhere(
    (kitab) => kitab.id == chosen,
    orElse: () => kitabs.first,
  );
}, retry: _noRetry);

final chosenKitabProvider = AsyncNotifierProvider<ChosenKitabNotifier, String?>(
  ChosenKitabNotifier.new,
);

class ChosenKitabNotifier extends AsyncNotifier<String?> {
  static const _key = 'tafsir_kitab';

  @override
  Future<String?> build() async =>
      (await SharedPreferences.getInstance()).getString(_key);

  Future<void> choose(String id) async {
    state = AsyncData(id);
    await (await SharedPreferences.getInstance()).setString(_key, id);
  }
}

final tafsirTextScaleProvider =
    AsyncNotifierProvider<TafsirTextScaleNotifier, double>(
      TafsirTextScaleNotifier.new,
    );

/// Ukuran teks bacaan tafsir, dikalikan dengan ukuran teks dari sistem.
class TafsirTextScaleNotifier extends AsyncNotifier<double> {
  static const min = 0.8;
  static const max = 1.8;
  static const _key = 'tafsir_text_scale';

  @override
  Future<double> build() async =>
      (await SharedPreferences.getInstance()).getDouble(_key) ?? 1;

  void preview(double scale) => state = AsyncData(scale);

  Future<void> save(double scale) async {
    preview(scale);
    await (await SharedPreferences.getInstance()).setDouble(_key, scale);
  }
}

typedef TafsirKey = ({String kitabId, int surah, int ayah});

/// Null jika kitab ini tidak memuat tafsir ayat tersebut.
final tafsirProvider = FutureProvider.autoDispose.family<Tafsir?, TafsirKey>(
  (ref, key) => ref
      .watch(quranRepositoryProvider)
      .getTafsir(key.kitabId, key.surah, key.ayah),
  retry: _noRetry,
);
