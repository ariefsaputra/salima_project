import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/account/account_repository.dart';
import '../../../../core/network/api_client.dart';
import '../../../../core/network/api_exception.dart';
import '../../data/models/last_read.dart';
import '../../data/repositories/last_read_repository.dart';
import 'quran_provider.dart';

final lastReadRepositoryProvider = Provider<LastReadRepository>(
  (ref) => LastReadRepository(ref.watch(apiClientProvider)),
);

final lastReadProvider = AsyncNotifierProvider<LastReadNotifier, LastRead?>(
  LastReadNotifier.new,
);

/// Posisi baca selalu disimpan di HP dulu, lalu dikirim ke server. Yang gagal
/// terkirim dicoba lagi pada perubahan berikutnya, saat aplikasi dibuka, dan
/// saat aplikasi kembali ke depan.
class LastReadNotifier extends AsyncNotifier<LastRead?> {
  Future<void>? _syncing;

  @override
  Future<LastRead?> build() async {
    final lifecycle = AppLifecycleListener(onResume: () => unawaited(sync()));
    ref.onDispose(lifecycle.dispose);

    final saved = await ref.watch(lastReadRepositoryProvider).getLastRead();
    unawaited(Future.microtask(sync));
    return saved;
  }

  Future<void> save(LastRead lastRead) async {
    final previous = await future;
    // Ketelitian server, supaya jawabannya dapat dibandingkan.
    var updatedAt = DateTime.fromMillisecondsSinceEpoch(
      lastRead.updatedAt.millisecondsSinceEpoch,
      isUtc: true,
    );

    // Jam HP bisa dimundurkan, padahal server memenangkan waktu terbaru.
    if (previous != null && !updatedAt.isAfter(previous.updatedAt)) {
      updatedAt = previous.updatedAt.toUtc().add(
        const Duration(milliseconds: 1),
      );
    }

    await _set(lastRead.copyWith(updatedAt: updatedAt));
    unawaited(sync());
  }

  /// Tidak pernah melempar kesalahan: posisi di HP tetap berlaku.
  Future<void> sync() => _syncing ??= _sync();

  /// Dipakai saat akun berganti, karena sinkronisasi yang sedang berjalan
  /// mungkin masih memakai akun lama.
  Future<void> resync() async {
    await _syncing;
    await sync();
  }

  /// Menghapus posisi baca dari HP saja.
  Future<void> clear() {
    state = const AsyncData(null);
    return ref.read(lastReadRepositoryProvider).clearLastRead();
  }

  Future<void> _sync() async {
    try {
      await future;
      while (ref.mounted) {
        final sent = state.requireValue;
        final current = await _exchange(sent);
        if (!ref.mounted) return;

        // Pengguna sudah pindah halaman saat permintaan berjalan. Posisi
        // barunya yang dikirim.
        if (!identical(state.requireValue, sent)) continue;

        if (current != null) await _set(current);
        // Pindah halaman saat posisi tadi disimpan juga perlu dikirim.
        if (!ref.mounted || identical(state.requireValue, current ?? sent)) {
          return;
        }
      }
    } catch (error) {
      debugPrint('Terakhir dibaca belum tersinkron: $error');
    } finally {
      _syncing = null;
    }
  }

  /// Mengirim [local] dan mengembalikan posisi yang berlaku. Pengiriman ulang
  /// posisi yang sama tidak mengubah apa pun di server, jadi HP tidak perlu
  /// mencatat apa yang sudah terkirim atau ke akun mana.
  Future<LastRead?> _exchange(
    LastRead? local, {
    bool mayRenewAccount = true,
  }) async {
    final accounts = ref.read(accountRepositoryProvider);
    final repository = ref.read(lastReadRepositoryProvider);
    // Yang belum pernah membaca tidak memerlukan akun.
    final account = local == null
        ? await accounts.current()
        : await accounts.currentOrGuest();
    if (account == null) return null;

    final ServerLastRead? server;
    try {
      server = local == null
          ? await repository.fetch(account.token)
          : await repository.send(account.token, local);
    } on ApiException catch (error) {
      if (error.statusCode != 401 || !mayRenewAccount) rethrow;

      // Token tidak berlaku lagi. Posisi di HP dikirim ke akun tamu baru.
      await accounts.forget(account);
      // Posisi yang sudah dihapus dari HP karena pemiliknya keluar tidak boleh
      // terkirim ke akun tamu baru.
      if (!ref.mounted || !identical(state.requireValue, local)) return null;
      return _exchange(local, mayRenewAccount: false);
    }
    if (server == null || !ref.mounted) return null;

    return LastRead(
      surahNumber: server.surahNumber,
      ayahNumber: server.ayahNumber,
      surahName: local?.surahNumber == server.surahNumber
          ? local!.surahName
          : await _surahName(server.surahNumber),
      pageNumber: server.pageNumber,
      updatedAt: server.updatedAt,
    );
  }

  Future<String> _surahName(int number) async {
    final surahs = await ref.read(quranRepositoryProvider).getSurahs();
    return surahs.firstWhere((surah) => surah.number == number).nameLatin;
  }

  Future<void> _set(LastRead lastRead) {
    state = AsyncData(lastRead);
    return ref.read(lastReadRepositoryProvider).saveLastRead(lastRead);
  }
}
