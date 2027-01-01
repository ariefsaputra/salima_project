import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_sign_in/google_sign_in.dart'
    show GoogleSignInException, GoogleSignInExceptionCode;
import 'package:salima/core/account/account_repository.dart';
import 'package:salima/core/account/google_identity.dart';
import 'package:salima/core/network/api_client.dart';
import 'package:salima/core/network/api_exception.dart';
import 'package:salima/core/storage/secure_store.dart';
import 'package:salima/features/profile/account_controller.dart';
import 'package:salima/features/quran/data/models/last_read.dart';
import 'package:salima/features/quran/presentation/providers/bookmark_provider.dart';
import 'package:salima/features/quran/presentation/providers/last_read_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late FakeBackend backend;
  late MemorySecureStore secure;
  late FakeGoogleIdentity google;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    backend = FakeBackend();
    secure = MemorySecureStore();
    google = FakeGoogleIdentity();
  });

  /// Aplikasi yang baru dibuka dengan isi HP yang ada.
  Future<ProviderContainer> open() async {
    final container = ProviderContainer(
      overrides: [
        apiClientProvider.overrideWithValue(backend.client),
        secureStoreProvider.overrideWithValue(secure),
        googleIdentityProvider.overrideWithValue(google),
      ],
    );
    addTearDown(container.dispose);
    container.listen(accountProvider, (_, _) {});
    await container.read(bookmarksProvider.future);
    await container.read(lastReadProvider.future);
    await container.read(bookmarksProvider.notifier).sync();
    await container.read(lastReadProvider.notifier).sync();
    return container;
  }

  Set<String> bookmarksIn(ProviderContainer app) =>
      app.read(bookmarksProvider).requireValue.verseKeys;

  Future<String?> nameIn(ProviderContainer app) async =>
      (await app.read(accountProvider.future))?.google?.name;

  AccountController controllerOf(ProviderContainer app) =>
      app.read(accountControllerProvider.notifier);

  LastRead position(int ayah) => LastRead(
    surahNumber: 2,
    ayahNumber: ayah,
    surahName: 'Al-Baqarah',
    pageNumber: 2,
    updatedAt: DateTime.utc(2026, 12, 1),
  );

  test('penolakan Google tidak disebut dibatalkan', () {
    String message(String? description) => GoogleIdentity.messageFor(
      GoogleSignInException(
        code: GoogleSignInExceptionCode.canceled,
        description: description,
      ),
    );

    expect(message('[16] Account reauth failed.'), contains('kode 16'));
    for (final cancelled in [
      null,
      'activity is cancelled by the user.',
      '[16] Cancelled by user.',
    ]) {
      expect(message(cancelled), 'Login Google dibatalkan.');
    }
  });

  test('foto hanya diambil dari Google, dengan ukuran untuk Profil', () {
    expect(
      GoogleIdentity.photoUri(
        'https://lh3.googleusercontent.com/a/abc=s96-c',
      ).toString(),
      'https://lh3.googleusercontent.com/a/abc=s192-c',
    );
    for (final url in [
      null,
      '',
      'http://lh3.googleusercontent.com/a/abc=s96-c',
      'https://googleusercontent.com.contoh.test/a/abc=s96-c',
    ]) {
      expect(GoogleIdentity.photoUri(url), isNull);
    }
  });

  test('foto Google tersimpan di HP sampai akun keluar', () async {
    final photo = google.photo = Uint8List.fromList([1, 2, 3]);
    final app = await open();
    await controllerOf(app).signIn();
    app.dispose();

    final reopened = await open();
    expect((await reopened.read(accountProvider.future))!.photo, photo);

    await controllerOf(reopened).signOut();
    expect((await reopened.read(accountProvider.future))?.photo, isNull);
    expect(secure.values, isEmpty);
  });

  test('data tamu ikut pindah ke akun Google', () async {
    final app = await open();
    await app.read(bookmarksProvider.notifier).add(2, 255);
    await app.read(lastReadProvider.notifier).save(position(3));

    await controllerOf(app).signIn();

    expect(google.clientIds, ['web-client']);
    expect(await nameIn(app), 'Budi');
    expect(backend.accounts.keys, [backend.googleAccounts['id-budi']]);
    expect(backend.bookmarksOf(backend.accounts.keys.single), {'2:255'});
    expect(app.read(lastReadProvider).requireValue!.ayahNumber, 3);
    app.dispose();

    // Tetap masuk setelah aplikasi dibuka ulang, tanpa akun tamu baru.
    final reopened = await open();
    expect(await nameIn(reopened), 'Budi');
    expect(bookmarksIn(reopened), {'2:255'});
    expect(backend.accounts, hasLength(1));
  });

  test('akun yang sudah punya data muncul di HP baru', () async {
    backend.accounts['lama'] = {
      '18:10': {'verse_key': '18:10', 'updated_at': '2026-12-01T00:00:00.000Z'},
    };
    backend.googleAccounts['id-budi'] = 'lama';
    final app = await open();
    await app.read(bookmarksProvider.notifier).add(1, 1);

    await controllerOf(app).signIn();

    expect(bookmarksIn(app), {'1:1', '18:10'});
  });

  test('penghapusan yang belum terkirim tidak dibatalkan login', () async {
    final app = await open();
    final bookmarks = app.read(bookmarksProvider.notifier);
    await bookmarks.add(1, 1);
    await bookmarks.sync();
    google.whileChoosing = () async {
      backend.offline = true;
      await bookmarks.remove(1, 1);
      await bookmarks.sync();
      backend.offline = false;
    };

    await controllerOf(app).signIn();

    expect(bookmarksIn(app), isEmpty);
    expect(backend.bookmarksOf(backend.accounts.keys.single), isEmpty);
  });

  test('login yang gagal tidak mengubah akun tamu', () async {
    final app = await open();
    await app.read(bookmarksProvider.notifier).add(1, 1);
    await app.read(bookmarksProvider.notifier).sync();

    google.idToken = null;
    await expectLater(controllerOf(app).signIn(), throwsA(isA<ApiException>()));
    expect(app.read(accountControllerProvider), isFalse);
    expect(await nameIn(app), isNull);
    expect(backend.bookmarksOf('token-1'), {'1:1'});
  });

  test('keluar mengosongkan HP dan data tidak bocor ke tamu baru', () async {
    final app = await open();
    await app.read(bookmarksProvider.notifier).add(1, 1);
    await app.read(lastReadProvider.notifier).save(position(3));
    await controllerOf(app).signIn();

    await controllerOf(app).signOut();
    await app.read(bookmarksProvider.notifier).sync();
    await app.read(lastReadProvider.notifier).sync();

    expect(await nameIn(app), isNull);
    expect(bookmarksIn(app), isEmpty);
    expect(app.read(lastReadProvider).requireValue, isNull);
    expect(backend.accounts, isEmpty);
    expect(secure.values, isEmpty);

    // Masuk lagi mengembalikan semuanya.
    await controllerOf(app).signIn();
    expect(bookmarksIn(app), {'1:1'});
    expect(app.read(lastReadProvider).requireValue!.ayahNumber, 3);
  });

  test('sinkronisasi yang sedang berjalan tidak bocor saat keluar', () async {
    final app = await open();
    await app.read(bookmarksProvider.notifier).add(1, 1);
    await app.read(lastReadProvider.notifier).save(position(3));
    await controllerOf(app).signIn();

    final accounts = app.read(accountRepositoryProvider);
    // Jawaban untuk akun lama tiba setelah HP dikosongkan.
    backend.beforeSyncReply = () async {
      backend.beforeSyncReply = null;
      await accounts.signOut(() async {
        await app.read(bookmarksProvider.notifier).clear();
        await app.read(lastReadProvider.notifier).clear();
      });
    };
    await app.read(bookmarksProvider.notifier).sync();
    await app.read(lastReadProvider.notifier).sync();

    expect(bookmarksIn(app), isEmpty);
    expect(app.read(lastReadProvider).requireValue, isNull);
    expect(backend.accounts, isEmpty);
  });

  test('keluar ditolak selama bookmark belum terkirim', () async {
    final app = await open();
    await controllerOf(app).signIn();
    backend.offline = true;
    await app.read(bookmarksProvider.notifier).add(1, 1);

    await expectLater(
      controllerOf(app).signOut(),
      throwsA(isA<ApiException>()),
    );
    expect(await nameIn(app), 'Budi');
    expect(bookmarksIn(app), {'1:1'});
  });

  test('hapus akun mengosongkan server dan HP', () async {
    final app = await open();
    await app.read(bookmarksProvider.notifier).add(1, 1);
    await app.read(lastReadProvider.notifier).save(position(3));
    await controllerOf(app).signIn();

    await controllerOf(app).deleteAccount();
    await app.read(bookmarksProvider.notifier).sync();
    await app.read(lastReadProvider.notifier).sync();

    expect(await nameIn(app), isNull);
    expect(bookmarksIn(app), isEmpty);
    expect(app.read(lastReadProvider).requireValue, isNull);
    expect(backend.accounts, isEmpty);
    expect(backend.lastReads, isEmpty);
    expect(secure.values, isEmpty);

    // Masuk lagi membuka akun baru yang kosong.
    await controllerOf(app).signIn();
    expect(bookmarksIn(app), isEmpty);
    expect(app.read(lastReadProvider).requireValue, isNull);
  });

  test(
    'sinkronisasi yang sedang berjalan tidak bocor saat hapus akun',
    () async {
      final app = await open();
      await app.read(bookmarksProvider.notifier).add(1, 1);
      await app.read(lastReadProvider.notifier).save(position(3));
      await controllerOf(app).signIn();

      backend.beforeSyncReply = () async {
        backend.beforeSyncReply = null;
        await controllerOf(app).deleteAccount();
      };
      await app.read(bookmarksProvider.notifier).sync();
      await app.read(lastReadProvider.notifier).sync();

      expect(bookmarksIn(app), isEmpty);
      expect(app.read(lastReadProvider).requireValue, isNull);
      expect(backend.accounts, isEmpty);
    },
  );

  test('tamu dapat menghapus datanya', () async {
    final app = await open();
    await app.read(bookmarksProvider.notifier).add(1, 1);
    await app.read(bookmarksProvider.notifier).sync();
    expect(backend.accounts, hasLength(1));

    await controllerOf(app).deleteAccount();

    expect(backend.accounts, isEmpty);
    expect(bookmarksIn(app), isEmpty);
    expect(secure.values, isEmpty);
  });

  test('hapus akun yang gagal tidak mengubah isi HP', () async {
    final app = await open();
    await app.read(bookmarksProvider.notifier).add(1, 1);
    await controllerOf(app).signIn();

    backend.offline = true;
    await expectLater(
      controllerOf(app).deleteAccount(),
      throwsA(isA<ApiException>()),
    );
    expect(await nameIn(app), 'Budi');
    expect(bookmarksIn(app), {'1:1'});
    expect(app.read(accountControllerProvider), isFalse);
  });

  test('sesi berakhir tidak dilaporkan sebagai akun terhapus', () async {
    final app = await open();
    await app.read(bookmarksProvider.notifier).add(1, 1);
    await controllerOf(app).signIn();

    backend.accounts.clear();
    await expectLater(
      controllerOf(app).deleteAccount(),
      throwsA(
        isA<ApiException>().having(
          (error) => error.message,
          'message',
          contains('Masuk lagi'),
        ),
      ),
    );
    expect(await nameIn(app), isNull);
    expect(bookmarksIn(app), {'1:1'});
  });

  test('sesi yang dicabut menjadi tamu tanpa kehilangan data', () async {
    final app = await open();
    await app.read(bookmarksProvider.notifier).add(1, 1);
    await controllerOf(app).signIn();

    backend.accounts.clear();
    await app.read(bookmarksProvider.notifier).sync();

    expect(await nameIn(app), isNull);
    expect(bookmarksIn(app), {'1:1'});
  });
}
