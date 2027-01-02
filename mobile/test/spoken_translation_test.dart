import 'dart:convert';
import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:salima/core/network/api_client.dart';
import 'package:salima/core/network/api_exception.dart';
import 'package:salima/core/storage/json_cache.dart';
import 'package:salima/features/quran/data/models/indonesian_translation.dart';
import 'package:salima/features/quran/data/models/surah.dart';
import 'package:salima/features/quran/data/repositories/quran_audio_engine.dart';
import 'package:salima/features/quran/data/repositories/translation_voice.dart';
import 'package:salima/features/quran/presentation/providers/quran_audio_provider.dart';
import 'package:salima/features/quran/presentation/providers/quran_provider.dart';
import 'package:salima/features/quran/presentation/providers/recitation_download_provider.dart';
import 'package:salima/features/quran/presentation/providers/spoken_translation_provider.dart';
import 'package:salima/features/quran/presentation/widgets/quran_audio_bar.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support.dart';

void main() {
  test('indeks audio memuat 6.236 ayat', () {
    final index =
        jsonDecode(
              File('assets/data/translation_audio.json').readAsStringSync(),
            )
            as Map<String, dynamic>;
    expect(index, hasLength(114));
    expect(
      index.values.fold<int>(0, (sum, sizes) => sum + (sizes as List).length),
      6236,
    );
  });

  TestWidgetsFlutterBinding.ensureInitialized();
  late FakeBackend backend;
  late FakeAudioEngine engine;
  late FakeTranslationVoice voice;
  late ProviderContainer container;
  late List<Surah> surahs;

  setUp(() async {
    SharedPreferences.setMockInitialValues({'salima_spoken_translation': true});
    backend = FakeBackend();
    engine = FakeAudioEngine();
    voice = FakeTranslationVoice();
    container = ProviderContainer(
      overrides: [
        apiClientProvider.overrideWithValue(backend.client),
        jsonCacheProvider.overrideWithValue(MemoryCache()),
        quranAudioEngineProvider.overrideWithValue(engine),
        recitationStoreProvider.overrideWithValue(MemoryRecitationStore()),
        translationVoiceProvider.overrideWithValue(voice),
      ],
    );
    addTearDown(container.dispose);
    container.listen(quranAudioProvider, (_, _) {});
    surahs = await container.read(surahListProvider.future);
  });

  QuranAudioNotifier player() => container.read(quranAudioProvider.notifier);
  QuranAudio? audio() => container.read(quranAudioProvider);

  Future<void> play(int surah, int ayah) async {
    await player().playFrom(surahs[surah - 1], ayah);
    await pumpEventQueue();
  }

  /// Yang terdengar sampai [count] audio berikutnya, tanpa jeda heningnya.
  Future<List<String>> listen(int count) async {
    final heard = <String>[];
    for (var step = 0; step < 60 && heard.length < count; step++) {
      if (audio() == null) break;
      if (engine.urls[engine.index] != QuranAudioEngine.silence) {
        final ayah = audio()!.ayahNumber;
        heard.add(audio()!.translator == null ? '$ayah' : '$ayah id');
      }
      engine.finishAyah();
      await pumpEventQueue();
    }
    return heard;
  }

  test('setiap ayat disusul terjemahannya, juga di surah berikutnya', () async {
    await play(113, 1);
    expect(await listen(99), [
      '0',
      for (var ayah = 1; ayah <= 5; ayah++) ...['$ayah', '$ayah id'],
      '0',
      for (var ayah = 1; ayah <= 6; ayah++) ...['$ayah', '$ayah id'],
    ]);
    expect(voice.fetched, [
      for (var ayah = 1; ayah <= 5; ayah++) '113:$ayah',
      for (var ayah = 1; ayah <= 6; ayah++) '114:$ayah',
    ]);
    expect(engine.opened, 1);
    expect(audio(), isNull);
    expect(voice.files, isEmpty);
  });

  test('basmalah pembuka tidak diterjemahkan', () async {
    await play(2, 1);
    expect(await listen(4), ['0', '1', '1 id', '2']);
  });

  test('hanya beberapa ayat yang disiapkan, yang lewat dihapus', () async {
    await play(2, 1);
    expect(voice.fetched, hasLength(1));
    await listen(9);
    expect(audio()!.ayahNumber, 4);
    expect(voice.files.length, lessThanOrEqualTo(3));
  });

  test('ayat tidak menunggu, dan berlanjut setelah terjemahan siap', () async {
    voice.fetching = Completer();
    await play(1, 2);
    expect(engine.playing, isTrue);

    engine.finishAyah();
    expect(audio()!.isBuffering, isTrue);
    expect(audio()!.ayahNumber, 2);

    voice.fetching!.complete();
    await pumpEventQueue();
    expect(audio()!.translator, IndonesianTranslation.kingFahad.label);
    expect(await listen(2), ['2 id', '3']);
  });

  test('ulang ayat mengulang ayat beserta terjemahannya', () async {
    await play(1, 3);
    player().toggleRepeat();
    expect(await listen(5), ['3', '3 id', '3', '3 id', '3']);
    player().toggleRepeat();
    expect(await listen(2), ['3 id', '4']);
  });

  test('lompat ayat, juga dari basmalah', () async {
    await play(2, 1);
    await player().next();
    await pumpEventQueue();
    expect(await listen(2), ['1', '1 id']);
    await player().previous();
    await pumpEventQueue();
    expect(await listen(2), ['0', '1']);
  });

  test(
    'terjemahan yang gagal tidak memotong ayat, dan bisa dicoba lagi',
    () async {
      voice.error = const ApiException('Suara tidak ada.');
      await play(1, 2);
      expect(audio()!.phase, QuranAudioPhase.playing);
      engine.finishAyah();
      expect(audio()!.phase, QuranAudioPhase.failed);
      expect(audio()!.error, 'Suara tidak ada.');

      voice.error = null;
      await player().toggle();
      await pumpEventQueue();
      expect(await listen(2), ['2', '2 id']);
    },
  );

  test('dimatikan saat diputar: ayat yang sama, murottal saja', () async {
    await play(1, 2);
    await container.read(spokenTranslationProvider.notifier).select(false);
    await pumpEventQueue();
    expect(await listen(3), ['2', '3', '4']);
    expect(voice.files, isEmpty);
  });

  test('dinyalakan saat diputar: ayat yang sama, lalu terjemahannya', () async {
    await container.read(spokenTranslationProvider.notifier).select(false);
    await play(1, 2);
    await container.read(spokenTranslationProvider.notifier).select(true);
    await pumpEventQueue();
    expect(await listen(3), ['2', '2 id', '3']);
  });

  test('dinyalakan saat dijeda: tetap diam sampai dilanjutkan', () async {
    await container.read(spokenTranslationProvider.notifier).select(false);
    await play(1, 2);
    await player().toggle();
    await container.read(spokenTranslationProvider.notifier).select(true);
    await pumpEventQueue();
    expect(engine.playing, isFalse);

    await player().toggle();
    await pumpEventQueue();
    expect(await listen(2), ['2', '2 id']);
  });

  test('meminta tepat bagian ayatnya, dan menolak jawaban utuh', () async {
    final folder = await Directory.systemTemp.createTemp();
    addTearDown(() => folder.delete(recursive: true));
    final server = _PackServer();
    final voice = TranslationVoice(
      dio: Dio()..httpClientAdapter = server,
      root: () async => folder,
      index: () async => '{"2":[3,4,5]}',
    );

    final uri = await voice.fetch(2, 2);
    expect(server.requested, '${TranslationVoice.baseUrl}/002.bin');
    expect(File.fromUri(Uri.parse(uri)).readAsBytesSync(), [3, 4, 5, 6]);

    server.ignoresRange = true;
    await expectLater(voice.fetch(2, 3), throwsA(isA<ApiException>()));
    await voice.clear();
    expect(folder.listSync(), isEmpty);
  });

  testWidgets('tombol dan keterangan di bar', (tester) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.runAsync(() async {
      await container.read(spokenTranslationProvider.notifier).select(false);
      await play(1, 1);
    });
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(
          home: Scaffold(bottomNavigationBar: QuranAudioBar()),
        ),
      ),
    );

    await tester.tap(find.byTooltip('Bacakan terjemahan'));
    // Permintaannya berjalan sebagian di luar waktu tiruan.
    for (var i = 0; i < 5; i++) {
      await tester.pump();
      await tester.runAsync(pumpEventQueue);
    }
    engine.finishAyah();
    await tester.pumpAndSettle();
    expect(find.textContaining('Terjemahan ayat 1'), findsOneWidget);
    expect(find.textContaining('Suara otomatis'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}

/// Berkas berisi byte 0, 1, 2, dan seterusnya.
class _PackServer implements HttpClientAdapter {
  bool ignoresRange = false;
  String? requested;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requested = '${options.uri}';
    final all = List.generate(12, (index) => index);
    if (ignoresRange) return ResponseBody.fromBytes(all, 200);
    final range = '${options.headers['Range']}'.split('=').last.split('-');
    return ResponseBody.fromBytes(
      all.sublist(int.parse(range.first), int.parse(range.last) + 1),
      206,
    );
  }

  @override
  void close({bool force = false}) {}
}
