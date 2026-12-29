import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:salima/core/network/api_client.dart';
import 'package:salima/core/storage/json_cache.dart';
import 'package:salima/core/storage/secure_store.dart';
import 'package:salima/features/quran/data/models/last_read.dart';
import 'package:salima/features/quran/presentation/providers/bookmark_provider.dart';
import 'package:salima/features/quran/presentation/providers/last_read_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support.dart';

const _path = '/me/quran/last-read';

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
        jsonCacheProvider.overrideWithValue(MemoryCache()),
        secureStoreProvider.overrideWithValue(secure),
      ],
    );
    addTearDown(container.dispose);
    await container.read(lastReadProvider.future);
    await container.read(lastReadProvider.notifier).sync();
    return container;
  }

  Future<void> read(ProviderContainer app, int ayah, {DateTime? at}) => app
      .read(lastReadProvider.notifier)
      .save(
        LastRead(
          surahNumber: 2,
          ayahNumber: ayah,
          surahName: 'Al-Baqarah',
          pageNumber: 3,
          updatedAt: at ?? DateTime.now(),
        ),
      );

  Future<void> sync(ProviderContainer app) =>
      app.read(lastReadProvider.notifier).sync();

  LastRead? stateOf(ProviderContainer app) =>
      app.read(lastReadProvider).requireValue;

  Map<String, dynamic> onServer(String verseKey, int page, String time) {
    final [chapter, verse] = verseKey.split(':').map(int.parse).toList();
    return {
      'verse_key': verseKey,
      'chapter_id': chapter,
      'verse_number': verse,
      'page_number': page,
      'updated_at': time,
    };
  }

  test('yang belum pernah membaca tidak menghubungi server', () async {
    final app = await open();

    expect(stateOf(app), isNull);
    expect(backend.requests, isEmpty);
  });

  test('bacaan offline terkirim saat aplikasi kembali ke depan', () async {
    backend.offline = true;
    final app = await open();
    await read(app, 6);
    await sync(app);
    expect(stateOf(app)!.ayahNumber, 6);

    backend.offline = false;
    for (final state in [
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      binding.handleAppLifecycleStateChanged(state);
    }
    await pumpEventQueue();

    expect(backend.lastReads['token-1']!['verse_key'], '2:6');
    expect(backend.lastReads['token-1']!['page_number'], 3);
  });

  test('posisi lama tanpa zona waktu ikut terkirim', () async {
    SharedPreferences.setMockInitialValues({
      'salima_last_read':
          '{"surahNumber":2,"ayahNumber":6,"surahName":"Al-Baqarah",'
          '"pageNumber":3,"updatedAt":"2026-12-28T10:00:00.123456"}',
    });
    await open();

    expect(backend.lastReads['token-1']!['verse_key'], '2:6');
    expect(backend.lastReads['token-1']!['updated_at'], endsWith('Z'));
  });

  test(
    'halaman yang dibuka saat sinkronisasi berjalan ikut terkirim',
    () async {
      final app = await open();
      backend.beforeSyncReply = () async {
        backend.beforeSyncReply = null;
        await read(app, 7);
      };
      await read(app, 6);
      await sync(app);

      expect(stateOf(app)!.ayahNumber, 7);
      expect(backend.lastReads['token-1']!['verse_key'], '2:7');
    },
  );

  test('posisi yang lebih baru di server dipakai dan disimpan', () async {
    final first = await open();
    await read(first, 6);
    await sync(first);

    backend.lastReads['token-1'] = onServer(
      '18:10',
      294,
      '2099-01-01T00:00:00.000Z',
    );
    await sync(first);
    expect(stateOf(first)!.surahName, 'Al-Kahf');
    first.dispose();

    backend.offline = true;
    final second = await open();
    expect(stateOf(second)!.verseKey, '18:10');
    expect(stateOf(second)!.pageNumber, 294);

    // Jam HP ini tertinggal, tetapi bacaannya tetap yang terbaru.
    backend.offline = false;
    await read(second, 8);
    await sync(second);
    expect(backend.lastReads['token-1']!['verse_key'], '2:8');
  });

  test('posisi di HP yang hilang diambil lagi dari server', () async {
    final first = await open();
    await read(first, 6);
    await sync(first);
    first.dispose();

    SharedPreferences.setMockInitialValues({});
    final second = await open();
    expect(stateOf(second)!.verseKey, '2:6');
    expect(stateOf(second)!.surahName, 'Al-Baqarah');
  });

  test('akun tanpa posisi baca tidak dianggap gagal', () async {
    final app = await open();
    await app.read(bookmarksProvider.notifier).add(1, 1);
    await app.read(bookmarksProvider.notifier).sync();
    await sync(app);

    expect(backend.requests.last, _path);
    expect(stateOf(app), isNull);
  });

  test('jam HP yang terlalu maju mengikuti waktu server', () async {
    backend.serverTime = '2026-12-29T00:00:00.000Z';
    final app = await open();
    await read(app, 6, at: DateTime.utc(2050));
    await sync(app);
    expect(stateOf(app)!.updatedAt, DateTime.utc(2026, 12, 29));

    // Setelah jamnya dibetulkan, bacaan berikutnya tetap berlaku.
    backend.serverTime = '2026-12-30T00:00:00.000Z';
    await read(app, 7, at: DateTime.utc(2026, 12, 29, 12));
    await sync(app);
    expect(backend.lastReads['token-1']!['verse_key'], '2:7');
  });

  test('bookmark dan terakhir dibaca memakai satu akun', () async {
    final app = await open();
    await app.read(bookmarksProvider.future);
    Future<void> change(int ayah) async {
      await Future.wait([
        read(app, ayah),
        app.read(bookmarksProvider.notifier).add(2, ayah),
      ]);
      await Future.wait([
        sync(app),
        app.read(bookmarksProvider.notifier).sync(),
      ]);
    }

    await change(6);
    expect(backend.accounts.keys, ['token-1']);

    // Token yang ditolak juga hanya diganti sekali.
    backend.accounts.clear();
    await change(7);
    expect(backend.accounts.keys, ['token-2']);
    expect(backend.bookmarksOf('token-2'), {'2:6', '2:7'});
    expect(backend.lastReads['token-2']!['verse_key'], '2:7');
  });

  test('server yang terus menolak token tidak dicoba tanpa henti', () async {
    backend.failing[_path] = (401, {'success': false});
    final app = await open();
    await read(app, 6);
    await sync(app);

    expect(stateOf(app)!.ayahNumber, 6);
    expect(backend.requests, hasLength(4));
  });
}
