import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/account/account_repository.dart';
import '../../../../core/network/api_client.dart';
import '../../../../core/network/api_exception.dart';
import '../../data/models/bookmark.dart';
import '../../data/repositories/bookmark_repository.dart';

final bookmarkRepositoryProvider = Provider<BookmarkRepository>(
  (ref) => BookmarkRepository(ref.watch(apiClientProvider)),
);

final bookmarksProvider =
    AsyncNotifierProvider<BookmarksNotifier, BookmarkCollection>(
      BookmarksNotifier.new,
    );

/// Bookmark selalu disimpan di HP dulu, lalu dikirim ke server. Yang gagal
/// terkirim dicoba lagi pada perubahan berikutnya, saat aplikasi dibuka, dan
/// saat aplikasi kembali ke depan.
class BookmarksNotifier extends AsyncNotifier<BookmarkCollection> {
  Future<void>? _syncing;

  @override
  Future<BookmarkCollection> build() async {
    final lifecycle = AppLifecycleListener(onResume: () => unawaited(sync()));
    ref.onDispose(lifecycle.dispose);

    final saved = await ref.watch(bookmarkRepositoryProvider).load();
    unawaited(Future.microtask(sync));
    return saved;
  }

  Future<void> add(int surahNumber, int ayahNumber, {int? pageNumber}) =>
      _change(surahNumber, ayahNumber, pageNumber, isDeleted: false);

  Future<void> remove(int surahNumber, int ayahNumber) =>
      _change(surahNumber, ayahNumber, null, isDeleted: true);

  Future<void> _change(
    int surahNumber,
    int ayahNumber,
    int? pageNumber, {
    required bool isDeleted,
  }) async {
    final current = await future;
    // Ketukan ganda tidak perlu menjadi perubahan baru.
    if (current.verseKeys.contains('$surahNumber:$ayahNumber') != isDeleted) {
      return;
    }

    await _set(
      current.withChange(
        surahNumber: surahNumber,
        ayahNumber: ayahNumber,
        pageNumber: pageNumber,
        isDeleted: isDeleted,
        now: DateTime.now(),
      ),
    );
    unawaited(sync());
  }

  /// Tidak pernah melempar kesalahan: bookmark di HP tetap berlaku.
  Future<void> sync() => _syncing ??= _sync();

  /// Dipakai saat akun berganti, karena sinkronisasi yang sedang berjalan
  /// mungkin masih memakai akun lama.
  Future<void> resync() async {
    await _syncing;
    await sync();
  }

  /// Menghapus bookmark dari HP saja.
  Future<void> clear() => _set(BookmarkCollection());

  Future<void> _sync() async {
    try {
      await future;
      // Diulang selama masih ada perubahan, misalnya yang dibuat saat
      // permintaan sebelumnya berjalan.
      while (ref.mounted && await _syncOnce()) {}
    } catch (error) {
      debugPrint('Bookmark belum tersinkron: $error');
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
      // Pembaca yang tidak punya bookmark tidak memerlukan akun.
      if (state.requireValue.items.isEmpty) return false;
      account = await accounts.currentOrGuest();
    }
    if (!ref.mounted) return false;

    if (state.requireValue.accountKey != account.key) {
      await _set(state.requireValue.movedTo(account.key));
      if (!ref.mounted) return false;
    }

    final sent = state.requireValue.pending
        .take(BookmarkRepository.maxChanges)
        .toList();
    final List<Bookmark> server;

    try {
      server = await ref
          .read(bookmarkRepositoryProvider)
          .sync(account.token, sent);
    } on ApiException catch (error) {
      if (error.statusCode != 401 || !mayRenewAccount) rethrow;

      // Token tidak berlaku lagi. Isi HP dikirim ulang ke akun tamu baru.
      await accounts.forget(account);
      return ref.mounted && await _syncOnce(mayRenewAccount: false);
    }
    if (!ref.mounted) return false;
    // Akun berganti saat permintaan berjalan. Jawaban ini milik akun lama.
    if (state.requireValue.accountKey != account.key) return true;

    await _set(state.requireValue.merged(sent: sent, server: server));
    return ref.mounted && state.requireValue.pending.isNotEmpty;
  }

  Future<void> _set(BookmarkCollection bookmarks) {
    state = AsyncData(bookmarks);
    return ref.read(bookmarkRepositoryProvider).save(bookmarks);
  }
}
