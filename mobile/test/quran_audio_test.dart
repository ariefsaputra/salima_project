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

  test('surah diawali basmalah, lalu lanjut sampai akhir An-Nas', () async {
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
    await pumpEventQueue();
    for (final (number, ayahs) in [(113, 5), (114, 6)]) {
      engine.finishAyah();
      expect(audio()!.verseKey, '$number:${QuranAudio.basmalah}');
      for (var ayah = 1; ayah <= ayahs; ayah++) {
        engine.finishAyah();
        expect(engine.current, '$number${'$ayah'.padLeft(3, '0')}');
        expect(audio()!.verseKey, '$number:$ayah');
        await pumpEventQueue();
      }
    }
    // Disambung selagi berputar, bukan dibuka ulang.
    expect(engine.opened, 1);
    expect(player().hasNext, isFalse);

    engine.finishAyah();
    expect(audio(), isNull);
  });

  group('lanjut ke surah berikutnya', () {
    const nextPath = '/quran/recitations/7/chapters/113/verses';

    test('baru dimuat menjelang akhir surah', () async {
      await player().playFrom(surah(1), 1);
      await pumpEventQueue();
      expect(engine.urls, hasLength(7));
      for (var i = 0; i < 4; i++) {
        engine.finishAyah();
      }
      await pumpEventQueue();
      expect(audio()!.ayahNumber, 5);
      expect(engine.urls.length, greaterThan(7));
      expect(engine.opened, 1);
    });

    test('tombol lompat melewati batas surah', () async {
      await player().playFrom(surah(112), 4);
      expect(player().hasNext, isTrue);
      // Belum sempat disambung.
      await player().next();
      expect(audio()!.verseKey, '113:0');
      await player().playFrom(surah(112), 4);
      await pumpEventQueue();
      await player().next();
      expect(audio()!.verseKey, '113:0');
      await player().previous();
      expect(audio()!.verseKey, '112:4');
      expect(engine.current, '112004');
    });

    test('ulang ayat tetap di ayat terakhir', () async {
      await player().playFrom(surah(112), 4);
      player().toggleRepeat();
      await pumpEventQueue();
      engine.finishAyah();
      expect(audio()!.verseKey, '112:4');
    });

    test('ditutup selagi sambungan dimuat tidak berbunyi lagi', () async {
      await player().playFrom(surah(112), 4);
      await player().close();
      await pumpEventQueue();
      expect(audio(), isNull);
      expect(engine.playing, isFalse);
    });

    test('menunggu jika surah habis sebelum sambungannya siap', () async {
      await player().playFrom(surah(112), 4);
      engine.finishAyah();
      expect(audio()!.verseKey, '112:4');
      expect(audio()!.isBuffering, isTrue);
      await pumpEventQueue();
      expect(audio()!.verseKey, '113:0');
      expect(audio()!.isBuffering, isFalse);
    });

    test('yang gagal tidak memotong ayat, dan bisa dicoba lagi', () async {
      backend.failing[nextPath] = (
        404,
        {'success': false, 'message': 'Audio belum tersedia.'},
      );
      await player().playFrom(surah(112), 4);
      await pumpEventQueue();
      expect(audio()!.phase, QuranAudioPhase.playing);

      engine.finishAyah();
      expect(audio()!.phase, QuranAudioPhase.failed);
      expect(audio()!.error, 'Audio belum tersedia.');
      expect(audio()!.surah.number, 113);

      backend.failing.clear();
      await player().toggle();
      expect(audio()!.verseKey, '113:0');
      expect(audio()!.phase, QuranAudioPhase.playing);
    });

    test('yang gagal dicoba lagi di ayat berikutnya', () async {
      backend.failing[nextPath] = (500, {'success': false});
      await player().playFrom(surah(112), 2);
      await pumpEventQueue();
      backend.failing.clear();
      engine.finishAyah();
      await pumpEventQueue();
      engine
        ..finishAyah()
        ..finishAyah();
      expect(audio()!.verseKey, '113:0');
      expect(engine.opened, 1);
    });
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
