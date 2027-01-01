import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/account/account_repository.dart';
import '../../../core/network/api_client.dart';
import '../../../core/network/api_exception.dart';
import '../data/khatam_progress.dart';
import '../data/progress_targets.dart';
import '../data/quran_progress.dart';
import '../data/quran_progress_repository.dart';

final quranProgressRepositoryProvider = Provider<QuranProgressRepository>(
  (ref) => QuranProgressRepository(ref.watch(apiClientProvider)),
);

/// Jam HP. Diganti saat pengujian.
final clockProvider = Provider<DateTime Function()>((ref) => DateTime.now);

final quranProgressProvider =
    AsyncNotifierProvider<QuranProgressNotifier, QuranProgress>(
      QuranProgressNotifier.new,
    );

/// Progres selalu disimpan di HP dulu, lalu dikirim ke server. Yang gagal
/// terkirim dicoba lagi pada perubahan berikutnya, saat layar yang memakainya
/// dibuka, dan saat aplikasi kembali ke depan.
class QuranProgressNotifier extends AsyncNotifier<QuranProgress> {
  Future<void>? _syncing;

  @override
  Future<QuranProgress> build() async {
    final lifecycle = AppLifecycleListener(onResume: () => unawaited(sync()));
    ref.onDispose(lifecycle.dispose);

    final saved = await ref.watch(quranProgressRepositoryProvider).load();
    unawaited(Future.microtask(sync));
    return saved;
  }

  DateTime _now() => ref.read(clockProvider)();

  /// Menghitung [page] sebagai terbaca pada khatam yang sedang berjalan.
  Future<void> markPageRead(int page) async {
    final number = KhatamProgress(await future, today: _now()).number;
    await mark(MarkKind.khatam, number, [page]);
  }

  /// [date] dipakai untuk mengembalikan tanggal murajaah sebelumnya.
  Future<void> mark(
    MarkKind kind,
    int group,
    Iterable<int> items, {
    bool isMarked = true,
    String? date,
  }) => _change(
    (progress) => progress.withMarks(
      kind,
      group,
      items,
      isMarked: isMarked,
      date: date ?? dateKey(_now()),
      now: _now(),
    ),
  );

  Future<void> setKhatamTarget(int? dailyPages) =>
      _change((progress) => progress.withKhatamTarget(dailyPages, _now()));

  Future<void> setTahfidzTarget({
    required TahfidzScope scope,
    required int? number,
    required bool fromLast,
    required int dailyVerses,
  }) => _change(
    (progress) => progress.withTahfidzTarget(
      (updatedAt) => TahfidzTarget(
        scope: scope,
        number: number,
        fromLast: fromLast,
        dailyVerses: dailyVerses,
        updatedAt: updatedAt,
      ),
      _now(),
    ),
  );

  Future<void> _change(QuranProgress Function(QuranProgress) change) async {
    final current = await future;
    final next = change(current);
    if (identical(next, current)) return;

    await _set(next);
    unawaited(sync());
  }

  /// Tidak pernah melempar kesalahan: progres di HP tetap berlaku.
  Future<void> sync() => _syncing ??= _sync();

  /// Dipakai saat akun berganti, karena sinkronisasi yang sedang berjalan
  /// mungkin masih memakai akun lama.
  Future<void> resync() async {
    await _syncing;
    await sync();
  }

  /// Menghapus progres dari HP saja.
  Future<void> clear() => _set(QuranProgress());

  Future<void> _sync() async {
    try {
      await future;
      // Diulang selama masih ada perubahan, misalnya yang dibuat saat
      // permintaan sebelumnya berjalan.
      while (ref.mounted && await _syncOnce()) {}
    } catch (error) {
      debugPrint('Progres mengaji belum tersinkron: $error');
      if (ref.mounted && state.hasValue) {
        state = AsyncData(state.requireValue.withSyncFailed(true));
      }
    } finally {
      _syncing = null;
    }
  }

  /// Mengembalikan true jika masih ada perubahan yang perlu dikirim.
  Future<bool> _syncOnce({bool mayRenewAccount = true}) async {
    final accounts = ref.read(accountRepositoryProvider);
    var account = await accounts.current();

    if (account == null) {
      // Yang belum punya progres tidak memerlukan akun.
      if (state.requireValue.isEmpty) return false;
      account = await accounts.currentOrGuest();
    }
    if (!ref.mounted) return false;

    final previousKey = state.requireValue.accountKey;
    if (previousKey != account.key) {
      await _set(
        state.requireValue.movedTo(
          account.key,
          _now(),
          isMergedByServer: previousKey != null && account.google != null,
        ),
      );
      if (!ref.mounted) return false;
    }

    final current = state.requireValue;
    final sent = Map.fromEntries(
      current.pending.entries.take(QuranProgressRepository.maxChanges),
    );
    final sentTargets = current.pendingTargets;
    final QuranProgress server;

    try {
      server = await ref
          .read(quranProgressRepositoryProvider)
          .sync(account.token, sent, sentTargets);
    } on ApiException catch (error) {
      if (error.statusCode != 401 || !mayRenewAccount) rethrow;

      // Token tidak berlaku lagi. Isi HP dikirim ulang ke akun tamu baru.
      await accounts.forget(account);
      return ref.mounted && await _syncOnce(mayRenewAccount: false);
    }
    if (!ref.mounted) return false;
    // Akun berganti saat permintaan berjalan. Jawaban ini milik akun lama.
    if (state.requireValue.accountKey != account.key) return true;

    await _set(
      state.requireValue.merged(
        sent: sent,
        sentTargets: sentTargets,
        server: server,
      ),
    );
    return ref.mounted && state.requireValue.hasPending;
  }

  Future<void> _set(QuranProgress progress) {
    state = AsyncData(progress);
    return ref.read(quranProgressRepositoryProvider).save(progress);
  }
}
