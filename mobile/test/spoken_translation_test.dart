import 'dart:async';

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
import 'package:salima/features/quran/presentation/providers/translation_provider.dart';
import 'package:salima/features/quran/presentation/widgets/quran_audio_bar.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support.dart';

void main() {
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

  test('setiap ayat disusul terjemahannya sampai akhir surah', () async {
    await play(1, 1);
    expect(await listen(99), [
      for (var ayah = 1; ayah <= 7; ayah++) ...['$ayah', '$ayah id'],
    ]);
    expect(voice.spoken, hasLength(7));
    expect(audio(), isNull);
    expect(voice.files, isEmpty);
  });

  test('basmalah pembuka tidak diterjemahkan', () async {
    await play(2, 1);
    expect(await listen(4), ['0', '1', '1 id', '2']);
  });

  test('hanya beberapa ayat yang disiapkan, yang lewat dihapus', () async {
    await play(2, 1);
    expect(voice.spoken, hasLength(1));
    await listen(9);
    expect(audio()!.ayahNumber, 4);
    expect(voice.files.length, lessThanOrEqualTo(3));
  });

  test('ayat tidak menunggu, dan berlanjut setelah terjemahan siap', () async {
    voice.synthesizing = Completer();
    await play(1, 2);
    expect(engine.playing, isTrue);

    engine.finishAyah();
    expect(audio()!.isBuffering, isTrue);
    expect(audio()!.ayahNumber, 2);

    voice.synthesizing!.complete();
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

  test('ganti terjemahan membacakan teks yang baru', () async {
    await play(1, 2);
    final before = voice.spoken.first;
    voice.spoken.clear();
    await container
        .read(selectedTranslationProvider.notifier)
        .select(IndonesianTranslation.kemenag);
    await pumpEventQueue();
    expect(voice.spoken.first, isNot(before));
    engine.finishAyah();
    expect(audio()!.translator, IndonesianTranslation.kemenag.label);
  });

  test('tanda transliterasi dibaca sebagai huruf biasa', () {
    expect(
      TranslationVoice.spokenText(
        'ʻIsa dan Isrā`īl, Al-Qur`ān, ῌafṣah, Firʻawn, ‘Ād, ke\u00ADsom.',
      ),
      "Isa dan Isra'il, Al-Qur'an, Hafsah, Fir'awn, Ad, kesom.",
    );
  });

  testWidgets('tombol di bar, juga saat suaranya belum ada', (tester) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.runAsync(() async {
      await container.read(spokenTranslationProvider.notifier).select(false);
      await play(1, 1);
    });
    voice.available = false;
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(
          home: Scaffold(bottomNavigationBar: QuranAudioBar()),
        ),
      ),
    );

    await tester.tap(find.byTooltip('Bacakan terjemahan'));
    await tester.pumpAndSettle();
    expect(find.textContaining('belum punya suara'), findsOneWidget);
    expect(container.read(spokenTranslationProvider).value, isFalse);

    voice.available = true;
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
