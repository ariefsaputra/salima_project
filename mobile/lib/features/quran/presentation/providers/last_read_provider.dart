import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/models/last_read.dart';
import '../../data/repositories/last_read_repository.dart';

final lastReadRepositoryProvider = Provider<LastReadRepository>((ref) {
  return LastReadRepository();
});

final lastReadProvider = FutureProvider<LastRead?>((ref) async {
  final repository = ref.watch(lastReadRepositoryProvider);
  return repository.getLastRead();
});

/// Dipanggil oleh Quran Reader setiap kali posisi bacaan berubah.
Future<void> saveLastRead(
    WidgetRef ref, {
      required int surahNumber,
      required int ayahNumber,
      required String surahName,
    }) async {
  final repository = ref.read(lastReadRepositoryProvider);

  final lastRead = LastRead(
    surahNumber: surahNumber,
    ayahNumber: ayahNumber,
    surahName: surahName,
    updatedAt: DateTime.now(),
  );

  await repository.saveLastRead(lastRead);

  // Memperbarui data yang ditampilkan di Home.
  ref.invalidate(lastReadProvider);
}