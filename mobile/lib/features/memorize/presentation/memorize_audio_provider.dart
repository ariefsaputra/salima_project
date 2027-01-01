import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_exception.dart';
import '../../quran/data/repositories/quran_audio_engine.dart';
import '../../quran/presentation/providers/quran_audio_provider.dart';
import '../../quran/presentation/providers/quran_provider.dart';
import '../../quran/presentation/providers/reciter_provider.dart';
import '../data/memorize_scope.dart';
import '../data/memorize_settings.dart';
import 'memorize_settings_provider.dart';

enum MemorizeAudioPhase {
  loading,
  playing,

  /// Qari diam supaya pengguna menirukan ayatnya.
  echo,
  paused,
  failed,
}

class MemorizeAudio {
  const MemorizeAudio({
    required this.verses,
    required this.index,
    this.round = 1,
    this.phase = MemorizeAudioPhase.loading,
    this.error,
  });

  final List<Verse> verses;
  final int index;

  /// Bacaan ke berapa untuk ayat ini, mulai dari 1.
  final int round;
  final MemorizeAudioPhase phase;

  /// Terisi saat [phase] adalah [MemorizeAudioPhase.failed].
  final String? error;

  Verse get verse => verses[index];

  MemorizeAudio copyWith({
    int? index,
    int? round,
    MemorizeAudioPhase? phase,
    String? error,
  }) => MemorizeAudio(
    verses: verses,
    index: index ?? this.index,
    round: round ?? this.round,
    phase: phase ?? this.phase,
    error: error,
  );
}

/// Null selama tidak ada ayat yang diperdengarkan. Berhenti saat layarnya
/// ditutup.
final memorizeAudioProvider =
    NotifierProvider.autoDispose<MemorizeAudioNotifier, MemorizeAudio?>(
      MemorizeAudioNotifier.new,
    );

/// Memperdengarkan ayat satu per satu, masing-masing beberapa kali, dengan jeda
/// untuk menirukan.
class MemorizeAudioNotifier extends Notifier<MemorizeAudio?> {
  /// Jeda jika panjang ayatnya tidak diketahui.
  static const _unknownLength = Duration(seconds: 5);

  late QuranAudioEngine _engine;
  Timer? _echo;

  /// Alamat audio per surah yang sudah ditanyakan.
  var _urls = <int, Map<int, String>>{};

  /// Permintaan terakhir yang berlaku. Jawaban untuk yang lebih lama diabaikan.
  var _request = 0;

  /// Kabar dari pemutar sudah milik ayat yang sekarang.
  var _isOpen = false;

  /// Bacaan ini sudah terdengar, jadi kabar "selesai" berikutnya miliknya.
  /// Kabar yang sama bisa tiba lebih dari sekali.
  var _hasStarted = false;

  @override
  MemorizeAudio? build() {
    final engine = _engine = ref.watch(quranAudioEngineProvider);
    final subscription = engine.snapshots.listen(_onSnapshot);
    ref.onDispose(() {
      unawaited(subscription.cancel());
      _echo?.cancel();
      _request++;
      if (_isOpen) unawaited(engine.stop());
    });
    return null;
  }

  Future<void> play(List<Verse> verses, Verse from) async {
    final index = verses.indexOf(from);
    if (index < 0) return;

    // Pemutarnya sama dengan murottal biasa.
    if (ref.read(quranAudioProvider) != null) {
      await ref.read(quranAudioProvider.notifier).close();
      if (!ref.mounted) return;
    }
    _urls = {};
    await _open(MemorizeAudio(verses: verses, index: index));
  }

  Future<void> _open(MemorizeAudio audio) async {
    final request = ++_request;
    _echo?.cancel();
    _isOpen = false;
    _hasStarted = false;
    state = audio.copyWith(phase: MemorizeAudioPhase.loading);

    try {
      await _engine.pause();
      final url = await _urlOf(audio.verse);
      if (request != _request) return;

      await _engine.setRepeatOne(false);
      await _engine.open([url], index: 0);
      if (request != _request) return;
      _isOpen = true;
      await _engine.play();
    } catch (error) {
      if (request != _request || !ref.mounted) return;
      debugPrint('Audio hafalan gagal dimuat: $error');
      _fail(
        error is ApiException
            ? error.message
            : 'Audio gagal dimuat. Periksa koneksi internet.',
      );
    }
  }

  Future<String> _urlOf(Verse verse) async {
    final (surah, ayah) = verse;
    var urls = _urls[surah];
    if (urls == null) {
      final reciter = await ref.read(selectedReciterProvider.future);
      final audios =
          await downloadedRecitation(ref, reciter, surah) ??
          (await ref
                  .read(quranRepositoryProvider)
                  .getRecitation(reciter.id, surah))
              .ayahs;
      urls = _urls[surah] = {
        for (final audio in audios) audio.ayahNumber: audio.url,
      };
    }
    return urls[ayah] ??
        (throw const ApiException('Audio ayat ini belum tersedia.'));
  }

  void _onSnapshot(AudioSnapshot snapshot) {
    final audio = state;
    if (audio == null || !_isOpen) return;

    if (snapshot.failed) {
      return _fail('Audio terputus. Periksa koneksi internet.');
    }
    if (snapshot.completed) {
      if (!_hasStarted) return;
      _hasStarted = false;
      // Pemutar masih mengirim kabar ini, jadi perintah baru menyusul.
      final request = _request;
      scheduleMicrotask(() {
        if (request == _request && ref.mounted) _onFinished();
      });
      return;
    }
    if (snapshot.playing) _hasStarted = true;
    // Selama jeda, pemutar tidak menentukan keadaan.
    if (_hasStarted) {
      _setPhase(
        snapshot.playing
            ? MemorizeAudioPhase.playing
            : MemorizeAudioPhase.paused,
      );
    }
  }

  void _setPhase(MemorizeAudioPhase phase) {
    if (state!.phase != phase) state = state!.copyWith(phase: phase);
  }

  MemorizeSettings get _settings =>
      ref.read(memorizeSettingsProvider).value ?? const MemorizeSettings();

  void _onFinished() {
    if (!_settings.pausesToEcho) return unawaited(_advance());
    _setPhase(MemorizeAudioPhase.echo);
    _echo = Timer(_engine.duration ?? _unknownLength, _advance);
  }

  /// Mengulang ayat ini, atau pindah ke ayat berikutnya.
  Future<void> _advance() async {
    final audio = state;
    if (audio == null) return;
    final repeats = _settings.repeats;

    if (repeats == MemorizeSettings.endless || audio.round < repeats) {
      state = audio.copyWith(
        round: audio.round + 1,
        phase: MemorizeAudioPhase.playing,
      );
      await _engine.seekTo(0);
      await _engine.play();
    } else if (audio.index + 1 < audio.verses.length) {
      await _open(audio.copyWith(index: audio.index + 1, round: 1));
    } else {
      await close();
    }
  }

  /// Menjeda, melanjutkan, atau mencoba lagi setelah gagal.
  Future<void> toggle() async {
    final audio = state;
    switch (audio?.phase) {
      case MemorizeAudioPhase.playing:
        await _engine.pause();
      case MemorizeAudioPhase.echo:
        _echo?.cancel();
        _setPhase(MemorizeAudioPhase.paused);
        await _engine.pause();
      case MemorizeAudioPhase.paused when _hasStarted:
        await _engine.play();
      case MemorizeAudioPhase.paused:
        // Dijeda saat giliran menirukan, jadi bacaannya sudah selesai.
        await _advance();
      case MemorizeAudioPhase.failed:
        await _open(audio!);
      case MemorizeAudioPhase.loading || null:
        return;
    }
  }

  Future<void> close() async {
    _request++;
    _echo?.cancel();
    _isOpen = false;
    state = null;
    await _engine.stop();
  }

  void _fail(String message) {
    _echo?.cancel();
    _isOpen = false;
    state = state!.copyWith(phase: MemorizeAudioPhase.failed, error: message);
  }
}
