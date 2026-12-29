import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:salima/core/network/api_client.dart';
import 'package:salima/core/storage/secure_store.dart';
import 'package:salima/features/quran/data/models/bookmark.dart';
import 'package:salima/features/quran/data/repositories/bookmark_repository.dart';
import 'package:salima/features/quran/presentation/providers/bookmark_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support.dart';

void main() {
  final binding = TestWidgetsFlutterBinding.ensureInitialized();

  late FakeBackend backend;
  late MemorySecureStore secure;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    backend = FakeBackend();
    secure = MemorySecureStore();
  });

  /// Aplikasi yang baru dibuka dengan isi HP yang ada.
  Future<ProviderContainer> open() async {
    final container = ProviderContainer(
      overrides: [
        apiClientProvider.overrideWithValue(backend.client),
        secureStoreProvider.overrideWithValue(secure),
      ],
    );
    addTearDown(container.dispose);
    await container.read(bookmarksProvider.future);
    await container.read(bookmarksProvider.notifier).sync();
    return container;
  }

  BookmarkCollection stateOf(ProviderContainer app) =>
      app.read(bookmarksProvider).requireValue;

  test('bookmark offline terkirim saat aplikasi kembali ke depan', () async {
    backend.offline = true;
    final app = await open();
    final bookmarks = app.read(bookmarksProvider.notifier);
    await bookmarks.add(2, 255, pageNumber: 42);
    await bookmarks.sync();
    expect(stateOf(app).verseKeys, {'2:255'});
    expect(stateOf(app).syncFailed, isTrue);

    backend.offline = false;
    for (final state in [
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      binding.handleAppLifecycleStateChanged(state);
    }
    await pumpEventQueue();

    expect(backend.bookmarksOf('token-1'), {'2:255'});
    expect(stateOf(app).pending, isEmpty);
    expect(stateOf(app).syncFailed, isFalse);
    expect(stateOf(app).items.single.pageNumber, 42);
  });

  test('bookmark dan akun tetap ada setelah aplikasi dibuka ulang', () async {
    final first = await open();
    await first.read(bookmarksProvider.notifier).add(2, 255, pageNumber: 42);
    await first.read(bookmarksProvider.notifier).sync();
    first.dispose();

    final second = await open();
    expect(stateOf(second).items.single.pageNumber, 42);
    expect(backend.accounts, hasLength(1));
  });

  test('perubahan saat sinkronisasi berjalan tidak hilang', () async {
    final app = await open();
    final bookmarks = app.read(bookmarksProvider.notifier);
    backend.beforeSyncReply = () async {
      backend.beforeSyncReply = null;
      await bookmarks.remove(1, 1);
      await bookmarks.add(1, 2);
    };
    await bookmarks.add(1, 1);
    await bookmarks.sync();

    expect(stateOf(app).verseKeys, {'1:2'});
    expect(backend.bookmarksOf('token-1'), {'1:2'});
  });

  test('perubahan dari perangkat lain ikut diterapkan', () async {
    final app = await open();
    final bookmarks = app.read(bookmarksProvider.notifier);
    await bookmarks.add(1, 1);
    await bookmarks.sync();

    const later = '2099-01-01T00:00:00.000Z';
    backend.accounts['token-1']!.addAll({
      '1:1': {'verse_key': '1:1', 'deleted': true, 'updated_at': later},
      '18:10': {'verse_key': '18:10', 'updated_at': later},
    });
    await bookmarks.sync();
    expect(stateOf(app).verseKeys, {'18:10'});

    // Jam HP ini tertinggal, tetapi penghapusannya tetap yang terbaru.
    await bookmarks.remove(18, 10);
    await bookmarks.sync();
    expect(backend.bookmarksOf('token-1'), isEmpty);
  });

  test('token yang ditolak diganti dan semua bookmark dikirim ulang', () async {
    final app = await open();
    final bookmarks = app.read(bookmarksProvider.notifier);
    await bookmarks.add(1, 1);
    await bookmarks.add(1, 2);
    await bookmarks.sync();

    backend.accounts.clear();
    await bookmarks.remove(1, 1);
    await bookmarks.sync();

    expect(backend.accounts.keys, ['token-2']);
    expect(backend.bookmarksOf('token-2'), {'1:2'});
    expect(stateOf(app).verseKeys, {'1:2'});
  });

  test('HP yang kehilangan token mengirim ulang ke akun baru', () async {
    final first = await open();
    await first.read(bookmarksProvider.notifier).add(1, 1);
    await first.read(bookmarksProvider.notifier).sync();
    first.dispose();

    secure.values.clear();
    final second = await open();
    expect(stateOf(second).verseKeys, {'1:1'});
    expect(backend.bookmarksOf('token-2'), {'1:1'});
  });

  test('server yang terus menolak token tidak dicoba tanpa henti', () async {
    backend.failing['/me/quran/bookmarks/sync'] = (401, {'success': false});
    final app = await open();
    await app.read(bookmarksProvider.notifier).add(1, 1);
    await app.read(bookmarksProvider.notifier).sync();

    expect(stateOf(app).verseKeys, {'1:1'});
    expect(stateOf(app).syncFailed, isTrue);
    expect(backend.requests, hasLength(4));
  });

  test('lebih dari 500 perubahan dikirim bertahap', () async {
    await BookmarkRepository(backend.client).save(
      BookmarkCollection(
        entries: [
          for (var ayah = 1; ayah <= 286; ayah++)
            for (final surah in [2, 3, 4])
              Bookmark(
                surahNumber: surah,
                ayahNumber: ayah,
                updatedAt: DateTime.utc(2026),
              ),
        ],
      ),
    );
    final app = await open();

    expect(stateOf(app).pending, isEmpty);
    expect(stateOf(app).items, hasLength(858));
    expect(backend.bookmarksOf('token-1'), hasLength(858));
  });
}
