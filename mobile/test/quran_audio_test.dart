import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:salima/core/network/api_client.dart';
import 'package:salima/core/storage/json_cache.dart';
import 'package:salima/features/quran/data/models/surah.dart';
import 'package:salima/features/quran/presentation/providers/quran_audio_provider.dart';
import 'package:salima/features/quran/presentation/providers/quran_provider.dart';

import 'package:salima/features/quran/data/models/reciter.dart';
import 'package:salima/features/quran/presentation/providers/recitation_download_provider.dart';
import 'package:salima/features/quran/presentation/providers/reciter_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late FakeBackend backend;
  late FakeAudioEngine engine;
  late ProviderContainer container;
  late List<Surah> surahs;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    backend = FakeBackend();
    engine = FakeAudioEngine();
    container = ProviderContainer(
      overrides: [
        apiClientProvider.overrideWithValue(backend.client),
        jsonCacheProvider.overrideWithValue(MemoryCache()),
        quranAudioEngineProvider.overrideWithValue(engine),
        recitationStoreProvider.overrideWithValue(MemoryRecitationStore()),
      ],
    );
    addTearDown(container.dispose);
    container.listen(quranAudioProvider, (_, _) {});
    surahs = await container.read(surahListProvider.future);
  });

  QuranAudioNotifier player() => container.read(quranAudioProvider.notifier);
  QuranAudio? audio() => container.read(quranAudioProvider);
  Surah surah(int number) => surahs[number - 1];

  test('surah diawali basmalah, diputar berurutan, lalu selesai', () async {
    await player().playFrom(surah(112), 1);
    expect(engine.current, '001001');
    expect(audio()!.ayahNumber, QuranAudio.basmalah);
    expect(audio()!.phase, QuranAudioPhase.playing);
    expect(audio()!.reciter, 'Mishari Rashid al-\'Afasy');
    expect(player().hasPrevious, isFalse);

    for (var ayah = 1; ayah <= 4; ayah++) {
      engine.finishAyah();
      expect(engine.current, '11200$ayah');
      expect(audio()!.ayahNumber, ayah);
    }
    expect(player().hasNext, isFalse);

    engine.finishAyah();
    expect(audio(), isNull);
  });

  test('Al-Fatihah dan At-Taubah tidak diberi basmalah tambahan', () async {
    await player().playFrom(surah(1), 1);
    expect(engine.urls, hasLength(7));
    expect(audio()!.ayahNumber, 1);

    await player().playFrom(surah(9), 1);
    expect(engine.current, '009001');
    expect(audio()!.ayahNumber, 1);
  });

  test('mulai di tengah surah, lalu lompat tanpa memuat ulang', () async {
    await player().playFrom(surah(2), 5);
    expect(engine.current, '002005');

    await player().next();
    expect(engine.current, '002006');
    await player().previous();
    await player().previous();
    expect(audio()!.ayahNumber, 4);
    await player().playFrom(surah(2), 9);
    expect(engine.current, '002009');
    expect(engine.opened, 1);
  });

  test('ulang ayat tidak mengulang basmalah', () async {
    await player().playFrom(surah(112), 1);
    player().toggleRepeat();
    expect(engine.repeatOne, isFalse);

    engine.finishAyah();
    expect(audio()!.ayahNumber, 1);
    expect(engine.repeatOne, isTrue);
    engine.finishAyah();
    expect(audio()!.ayahNumber, 1);

    player().toggleRepeat();
    engine.finishAyah();
    expect(audio()!.ayahNumber, 2);
  });

  test('jeda dan lanjutkan', () async {
    await player().playFrom(surah(1), 1);
    await player().toggle();
    expect(audio()!.phase, QuranAudioPhase.paused);
    await player().toggle();
    expect(audio()!.phase, QuranAudioPhase.playing);
  });

  test('audio yang belum ada menampilkan pesan server', () async {
    backend.failing['/quran/recitations/7/chapters/114/verses'] = (
      404,
      {'success': false, 'message': 'Audio belum tersedia.'},
    );
    await player().playFrom(surah(114), 1);
    expect(audio()!.phase, QuranAudioPhase.failed);
    expect(audio()!.error, 'Audio belum tersedia.');
    expect(engine.opened, 0);
  });

  test('koneksi terputus dapat dicoba lagi dari ayat yang sama', () async {
    await player().playFrom(surah(1), 3);
    engine.breakConnection();
    expect(audio()!.phase, QuranAudioPhase.failed);
    expect(audio()!.error, contains('terputus'));

    engine.openError = Exception('offline');
    await player().toggle();
    expect(audio()!.phase, QuranAudioPhase.failed);

    engine.openError = null;
    await player().toggle();
    expect(engine.current, '001003');
    expect(audio()!.phase, QuranAudioPhase.playing);
    expect(audio()!.error, isNull);
  });

  test('menutup saat audio disiapkan membatalkan pemutaran', () async {
    engine.opening = Completer();
    final playing = player().playFrom(surah(1), 1);
    await pumpEventQueue();
    expect(engine.opened, 1);

    await player().close();
    engine.opening!.complete();
    await playing;
    expect(engine.playing, isFalse);
    expect(audio(), isNull);
  });

  group('ganti qari', () {
    const husary = Reciter(id: 6, name: 'Mahmoud Khalil Al-Husary');
    Future<void> select(Reciter reciter) async {
      await container.read(selectedReciterProvider.notifier).select(reciter);
      await pumpEventQueue();
    }

    test('bacaan berlanjut dari ayat yang sama', () async {
      await player().playFrom(surah(2), 5);
      expect(engine.urls[engine.index], contains('/Alafasy/'));

      await select(husary);
      expect(engine.urls[engine.index], contains('/qari6/'));
      expect(engine.current, '002005');
      expect(audio()!.reciter, 'Mahmoud Khalil Al-Husary');
      expect(audio()!.phase, QuranAudioPhase.playing);
    });

    test('basmalah pembuka dibacakan qari yang sama', () async {
      await select(husary);
      await player().playFrom(surah(112), 1);
      expect(engine.current, '001001');
      expect(engine.urls.every((url) => url.contains('/qari6/')), isTrue);
    });

    test('murottal yang dijeda tidak tiba-tiba berbunyi', () async {
      await player().playFrom(surah(1), 3);
      await player().toggle();
      await select(husary);
      expect(audio(), isNull);
      expect(engine.playing, isFalse);
    });

    test('pilihan yang sama tidak memuat ulang', () async {
      await player().playFrom(surah(1), 3);
      await select(Reciter.standard);
      expect(engine.opened, 1);
    });

    test('tetap dipakai setelah aplikasi dibuka lagi', () async {
      await select(husary);
      final next = ProviderContainer();
      addTearDown(next.dispose);
      expect((await next.read(selectedReciterProvider.future)).id, 6);
    });
  });
}
