import 'dart:async';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:salima/core/network/api_client.dart';
import 'package:salima/core/network/network_status.dart';
import 'package:salima/core/storage/json_cache.dart';
import 'package:salima/core/theme/app_theme.dart';
import 'package:salima/features/quran/data/models/recitation_download.dart';
import 'package:salima/features/quran/data/models/reciter.dart';
import 'package:salima/features/quran/data/models/surah.dart';
import 'package:salima/features/quran/data/repositories/recitation_store.dart';
import 'package:salima/features/quran/presentation/providers/quran_audio_provider.dart';
import 'package:salima/features/quran/presentation/providers/quran_provider.dart';
import 'package:salima/features/quran/presentation/providers/recitation_download_provider.dart';
import 'package:salima/features/quran/presentation/screens/surah_detail_screen.dart';
import 'package:salima/features/settings/settings_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support.dart';

const DownloadKey _fatihah = (reciterId: 7, surahNumber: 1);
const _mb = MemoryRecitationStore.ayahSize;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late FakeBackend backend;
  late MemoryRecitationStore store;
  late FakeNetwork network;
  late FakeAudioEngine engine;
  late ProviderContainer container;

  ProviderContainer newContainer() {
    final container = ProviderContainer(
      overrides: [
        apiClientProvider.overrideWithValue(backend.client),
        jsonCacheProvider.overrideWithValue(MemoryCache()),
        recitationStoreProvider.overrideWithValue(store),
        networkStatusProvider.overrideWithValue(network),
        quranAudioEngineProvider.overrideWithValue(engine),
      ],
    );
    container.listen(recitationDownloadsProvider, (_, _) {});
    container.listen(quranAudioProvider, (_, _) {});
    return container;
  }

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    backend = FakeBackend();
    store = MemoryRecitationStore();
    network = FakeNetwork();
    engine = FakeAudioEngine();
    container = newContainer();
    addTearDown(() => container.dispose());
  });

  RecitationDownloads downloads() =>
      container.read(recitationDownloadsProvider).requireValue;
  RecitationDownloadsNotifier notifier() =>
      container.read(recitationDownloadsProvider.notifier);
  Future<Surah> surah(int number) async =>
      (await container.read(surahListProvider.future))[number - 1];
  Future<void> download(int number) async =>
      notifier().download(await surah(number), Reciter.standard);

  /// Aplikasi dibuka lagi setelah [age] sejak pencocokan terakhir.
  Future<void> reopen({required Duration age}) async {
    container.dispose();
    for (final item in store.saved.values.toList()) {
      store.saved[item.key] = item.copyWith(
        checkedAt: DateTime.now().subtract(age),
      );
    }
    store.fetched.clear();
    backend.requests.clear();
    container = newContainer();
    await container.read(recitationDownloadsProvider.future);
    await pumpEventQueue(times: 200);
  }

  Map<String, Object> reply(List<int> ayahs, {String folder = 'Alafasy'}) => {
    'success': true,
    'data': {
      'verses': [
        for (final ayah in ayahs)
          {
            'verse_key': '1:$ayah',
            'audio_url': 'https://audio.test/$folder/$ayah.mp3',
          },
      ],
    },
  };
  const path = '/quran/recitations/7/chapters/1/downloads';

  test('surah yang diunduh diputar tanpa internet', () async {
    await download(1);
    expect(downloads().items[_fatihah]!.isComplete, isTrue);
    expect(downloads().bytes, 7 * _mb);
    expect(downloads().active, isNull);

    backend.offline = true;
    final player = container.read(quranAudioProvider.notifier);
    await player.playFrom(await surah(1), 3);
    expect(engine.urls[engine.index], 'file:///murottal/7/1/3.mp3');
    expect(
      container.read(quranAudioProvider)!.reciter,
      'Mishari Rashid al-\'Afasy',
    );
  });

  test('basmalah pembuka ikut diunduh', () async {
    // Fixture unduhan berisi 7 ayat, sama dengan Al-Ma'un.
    await download(107);
    expect(store.fetched, hasLength(8));
    expect(store.fetched.first, endsWith('/001001.mp3'));

    backend.offline = true;
    await container
        .read(quranAudioProvider.notifier)
        .playFrom(await surah(107), 1);
    expect(engine.urls, hasLength(8));
    expect(engine.urls.first, 'file:///murottal/7/107/0.mp3');
  });

  test('daftar yang tidak lengkap di server tidak diunduh', () async {
    await download(2);
    final item = downloads().items.values.single;
    expect(item.isComplete, isFalse);
    expect(downloads().errors[item.key], contains('belum bisa diunduh'));
    expect(store.fetched, isEmpty);
  });

  test('hanya lewat Wi-Fi, kecuali pengguna mengizinkan', () async {
    network.wifi = false;
    await download(1);
    expect(store.fetched, isEmpty);
    expect(downloads().errors[_fatihah], contains('Wi-Fi'));

    await notifier().setWifiOnly(false);
    await notifier().resume(_fatihah);
    expect(downloads().items[_fatihah]!.isComplete, isTrue);
    expect(downloads().errors, isEmpty);
  });

  test('unduhan terputus dilanjutkan, tidak diulang dari awal', () async {
    store.onFetch = (url) async {
      if (url.endsWith('001004.mp3')) throw const SocketException('putus');
    };
    await download(1);
    expect(downloads().items[_fatihah]!.files, hasLength(3));
    expect(downloads().errors[_fatihah], contains('terputus'));

    // Yang belum lengkap tidak dipakai pemutar.
    await container
        .read(quranAudioProvider.notifier)
        .playFrom(await surah(1), 1);
    expect(engine.urls.first, startsWith('https://'));

    store.onFetch = null;
    await notifier().resume(_fatihah);
    expect(store.fetched, hasLength(7));
    expect(downloads().bytes, 7 * _mb);
  });

  test('membatalkan menghapus berkasnya dan lanjut ke antrean', () async {
    final reached = Completer<void>();
    final hold = Completer<void>();
    store.onFetch = (url) async {
      if (url.endsWith('001003.mp3') && !reached.isCompleted) {
        reached.complete();
        await hold.future;
      }
    };
    final first = download(1);
    await reached.future;
    final second = download(107);
    await pumpEventQueue();
    expect(downloads().active, _fatihah);
    expect(downloads().waiting, hasLength(1));

    final removing = notifier().remove(_fatihah);
    hold.complete();
    await Future.wait([first, second, removing]);
    expect(downloads().items.keys, [(reciterId: 7, surahNumber: 107)]);
    expect(downloads().errors, isEmpty);
    expect(store.saved.keys, [(reciterId: 7, surahNumber: 107)]);
    expect(store.audio.keys.where((key) => key.$1 == _fatihah), isEmpty);
  });

  group('pencocokan dengan server', () {
    setUp(() => download(1));

    test('tidak dilakukan jika masih baru', () async {
      await reopen(age: const Duration(days: 1));
      expect(backend.requests.where((path) => path.contains('download')), []);
    });

    test('mengganti berkas yang URL-nya berubah', () async {
      final verses = reply([1, 2, 3, 4, 5, 6, 7]);
      await reopen(age: const Duration(days: 1));
      backend.failing[path] = (200, verses);
      await reopen(age: const Duration(days: 4));
      expect(store.fetched, hasLength(7));

      await reopen(age: const Duration(days: 4));
      expect(store.fetched, isEmpty);
      expect(downloads().bytes, 7 * _mb);
      expect(
        downloads().items[_fatihah]!.checkedAt!.isAfter(
          DateTime.now().subtract(const Duration(minutes: 1)),
        ),
        isTrue,
      );
    });

    test('tidak memakai data seluler untuk mengganti berkas', () async {
      backend.failing[path] = (200, reply([1, 2, 3, 4, 5, 6, 7]));
      network.wifi = false;
      await reopen(age: const Duration(days: 4));
      expect(store.fetched, isEmpty);
      expect(downloads().items[_fatihah]!.isComplete, isTrue);
    });

    test('menghapus ayat yang ditarik', () async {
      backend.failing[path] = (200, reply([1, 2, 3, 4, 5, 6]));
      await reopen(age: const Duration(days: 4));
      expect(store.audio.keys.map((key) => key.$2), isNot(contains(7)));
      expect(downloads().items[_fatihah]!.isComplete, isFalse);
    });

    test('menghapus surah yang ditarik', () async {
      backend.failing[path] = (200, reply([]));
      await reopen(age: const Duration(days: 4));
      expect(downloads().items, isEmpty);
      expect(store.audio, isEmpty);
    });

    test('gangguan server tidak menghapus apa pun', () async {
      backend.failing[path] = (502, {'success': false, 'message': 'Gagal.'});
      await reopen(age: const Duration(days: 30));
      expect(downloads().items[_fatihah]!.isComplete, isTrue);

      backend
        ..failing.clear()
        ..offline = true;
      await reopen(age: const Duration(days: 30));
      expect(downloads().items[_fatihah]!.isComplete, isTrue);
    });
  });

  group('penyimpanan', () {
    late Directory root;
    late _AudioHost host;
    late RecitationStore files;
    const item = RecitationDownload(
      reciter: Reciter.standard,
      surahNumber: 1,
      surahName: 'Al-Fatihah',
      ayahCount: 7,
      total: 7,
      files: {1: 'https://audio.test/1.mp3'},
      bytes: 3,
    );

    setUp(() async {
      root = await Directory.systemTemp.createTemp('murottal');
      addTearDown(() => root.delete(recursive: true));
      host = _AudioHost();
      files = RecitationStore(
        dio: Dio()..httpClientAdapter = host,
        root: () async => root,
      );
    });
    Future<int> fetch() => files.fetch(
      _fatihah,
      1,
      'https://audio.test/1.mp3',
      cancelToken: CancelToken(),
    );

    test('menyimpan, membaca, dan menghapus', () async {
      expect(await files.readAll(), isEmpty);
      await files.save(item);
      expect(await files.playlist(item), isNull);
      expect(await fetch(), 3);

      final read = (await files.readAll()).single;
      expect(read.toJson(), item.toJson());
      final playlist = await files.playlist(read);
      expect(File.fromUri(Uri.parse(playlist![1]!)).lengthSync(), 3);

      await files.delete(_fatihah);
      expect(await files.readAll(), isEmpty);
    });

    test('halaman login Wi-Fi tidak disimpan sebagai audio', () async {
      await fetch();
      host.type = 'text/html';
      await expectLater(fetch(), throwsFormatException);
      // Berkas lama tetap utuh.
      expect(await files.size(_fatihah, 1), 3);
    });

    test('daftar yang rusak dibuang tanpa mengganggu yang lain', () async {
      await files.save(item);
      final broken = File('${root.path}/murottal/7/2/unduhan.json');
      await broken.create(recursive: true);
      await broken.writeAsString('{');
      expect(await files.readAll(), hasLength(1));
      expect(broken.existsSync(), isFalse);
    });
  });

  group('layar', () {
    /// Dibuat di dalam waktu tiruan milik testWidgets.
    void useFreshContainer() {
      container.dispose();
      container = newContainer();
    }

    final fatihah = Surah.fromJson(
      ((readFixture('chapters')! as Map)['chapters'] as List).first
          as Map<String, dynamic>,
    );

    Future<void> pump(WidgetTester tester, Widget home) async {
      tester.view.physicalSize = const Size(1080, 2340);
      tester.view.devicePixelRatio = 2.75;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(theme: AppTheme.light, home: home),
        ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('memilih qari di Pengaturan', (tester) async {
      useFreshContainer();
      await pump(tester, const SettingsScreen());
      expect(find.text('Mishari Rashid al-\'Afasy'), findsOneWidget);

      await tester.tap(find.text('Qari murottal'));
      await tester.pumpAndSettle();
      expect(find.text('Mujawwad'), findsOneWidget);
      await tester.tap(find.text('Murattal'));
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(
        find.text('Mohamed Siddiq al-Minshawi · Murattal'),
        findsOneWidget,
      );
    });

    testWidgets('mengunduh dari surah, lalu menghapus', (tester) async {
      useFreshContainer();
      await pump(tester, SurahDetailScreen(surah: fatihah));
      await tester.tap(find.text('Unduh'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Tersimpan'));
      await tester.pumpAndSettle();
      expect(find.text('1 surah · 7,0 MB'), findsOneWidget);

      await tester.tap(find.byTooltip('Hapus unduhan Al-Fatihah'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Ya, hapus'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Belum ada surah'), findsOneWidget);
      expect(store.audio, isEmpty);
    });

    testWidgets('alasan gagal tampil, juga dengan huruf besar', (tester) async {
      useFreshContainer();
      tester.platformDispatcher.textScaleFactorTestValue = 1.6;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      network.wifi = false;
      await pump(tester, SurahDetailScreen(surah: fatihah));
      await tester.tap(find.text('Unduh'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Tidak ada Wi-Fi'), findsOneWidget);
      expect(find.text('Lanjutkan unduhan'), findsOneWidget);

      await pump(tester, const SettingsScreen());
      await tester.tap(find.text('Murottal offline'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Tidak ada Wi-Fi'), findsWidgets);
      expect(tester.takeException(), isNull);
    });
  });
}

class _AudioHost implements HttpClientAdapter {
  String type = 'audio/mpeg';

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<List<int>>? requestStream,
    Future<void>? cancelFuture,
  ) async => ResponseBody.fromBytes(
    [1, 2, 3],
    200,
    headers: {
      'content-type': [type],
    },
  );

  @override
  void close({bool force = false}) {}
}
