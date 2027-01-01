import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/account/account_repository.dart';
import '../../core/account/google_identity.dart';
import '../../core/network/api_exception.dart';
import '../progress/presentation/quran_progress_provider.dart';
import '../quran/presentation/providers/bookmark_provider.dart';
import '../quran/presentation/providers/last_read_provider.dart';

/// Bernilai true selama proses masuk, keluar, atau hapus akun berjalan.
final accountControllerProvider = NotifierProvider<AccountController, bool>(
  AccountController.new,
);

class AccountController extends Notifier<bool> {
  @override
  bool build() => false;

  Future<Account> signIn() => _busy(() async {
    final accounts = ref.read(accountRepositoryProvider);
    final clientId = await accounts.googleClientId();
    final login = await ref.read(googleIdentityProvider).requestLogin(clientId);

    // Penghapusan bookmark yang belum terkirim harus sampai ke akun tamu dulu,
    // supaya bookmark itu tidak ikut pindah.
    await _sync();
    final account = await accounts.signInWithGoogle(
      login.idToken,
      photo: login.photo,
    );
    await _sync();
    return account;
  });

  Future<void> signOut() => _busy(() async {
    final accounts = ref.read(accountRepositoryProvider);
    await _sync();

    if ((await accounts.current())?.google == null) {
      throw const ApiException(
        'Sesi akun Google sudah berakhir. Data di HP ini tetap ada sebagai '
        'data tamu.',
      );
    }
    final bookmarks = ref.read(bookmarksProvider).requireValue;
    if (bookmarks.syncFailed || bookmarks.pending.isNotEmpty) {
      throw const ApiException(
        'Bookmark belum tersimpan di akun Anda. Periksa koneksi internet, '
        'lalu coba keluar lagi.',
      );
    }

    final progress = ref.read(quranProgressProvider).requireValue;
    if (progress.syncFailed || progress.hasPending) {
      throw const ApiException(
        'Progres mengaji belum tersimpan di akun Anda. Periksa koneksi '
        'internet, lalu coba keluar lagi.',
      );
    }

    await accounts.signOut(_clearPhone);
  });

  /// Tidak menunggu sinkronisasi, karena datanya memang akan dihapus.
  Future<void> deleteAccount() => _busy(
    () => ref.read(accountRepositoryProvider).deleteAccount(_clearPhone),
  );

  Future<void> _clearPhone() async {
    await ref.read(bookmarksProvider.notifier).clear();
    await ref.read(lastReadProvider.notifier).clear();
    await ref.read(quranProgressProvider.notifier).clear();
  }

  Future<void> _sync() => Future.wait([
    ref.read(bookmarksProvider.notifier).resync(),
    ref.read(lastReadProvider.notifier).resync(),
    ref.read(quranProgressProvider.notifier).resync(),
  ]);

  Future<T> _busy<T>(Future<T> Function() action) async {
    state = true;
    try {
      return await action();
    } finally {
      if (ref.mounted) state = false;
    }
  }
}
