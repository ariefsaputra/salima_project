import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/network/api_exception.dart';
import '../../data/models/reciter.dart';
import '../../data/models/surah.dart';
import '../../data/models/surah_recitation.dart';
import '../../data/repositories/quran_audio_engine.dart';
import 'quran_provider.dart';
import 'recitation_download_provider.dart';
import 'reciter_provider.dart';

final quranAudioEngineProvider = Provider<QuranAudioEngine>((ref) {
  final engine = JustAudioEngine();
  ref.onDispose(engine.dispose);
  return engine;
});

/// Null selama tidak ada murottal yang dibuka.
final quranAudioProvider = NotifierProvider<QuranAudioNotifier, QuranAudio?>(
  QuranAudioNotifier.new,
);

enum QuranAudioPhase { loading, playing, paused, failed }

class QuranAudio {
  const QuranAudio({
    required this.surah,
    required this.ayahNumber,
    this.reciter = '',
    this.phase = QuranAudioPhase.loading,
    this.isBuffering = false,
    this.repeatsAyah = false,
    this.error,
  });

  /// Basmalah pembuka surah tidak bernomor ayat.
  static const basmalah = 0;

  final Surah surah;

  /// [basmalah] selama basmalah pembuka dibacakan.
  final int ayahNumber;
  final String reciter;
  final QuranAudioPhase phase;
  final bool isBuffering;
  final bool repeatsAyah;

  /// Terisi saat [phase] adalah [QuranAudioPhase.failed].
  final String? error;

  String get verseKey => '${surah.number}:$ayahNumber';

  QuranAudio copyWith({
    int? ayahNumber,
    String? reciter,
    QuranAudioPhase? phase,
    bool? isBuffering,
    bool? repeatsAyah,
    String? error,
  }) => QuranAudio(
    surah: surah,
    ayahNumber: ayahNumber ?? this.ayahNumber,
    reciter: reciter ?? this.reciter,
    phase: phase ?? this.phase,
    isBuffering: isBuffering ?? this.isBuffering,
    repeatsAyah: repeatsAyah ?? this.repeatsAyah,
    // Kesalahan lama tidak terbawa ke keadaan berikutnya.
    error: error,
  );
}

/// Memutar ayat demi ayat sampai akhir surah.
class QuranAudioNotifier extends Notifier<QuranAudio?> {
  late QuranAudioEngine _engine;

  /// Nomor ayat setiap audio di pemutar. Kosong jika belum siap diputar.
  var _queue = const <int>[];

  /// Permintaan terakhir yang berlaku. Jawaban untuk yang lebih lama diabaikan.
  var _request = 0;

  @override
  QuranAudio? build() {
    _engine = ref.watch(quranAudioEngineProvider);
    final subscription = _engine.snapshots.listen(_onSnapshot);
    ref.onDispose(subscription.cancel);
    ref.listen(selectedReciterProvider, (previous, next) {
      final before = previous?.value?.id;
      if (before != null && before != next.value?.id) _onReciterChanged();
    });
    return null;
  }

  /// Bacaan yang sedang terdengar dilanjutkan qari baru dari ayat yang sama.
  void _onReciterChanged() {
    final audio = state;
    if (audio == null) return;
    _queue = const [];

    switch (audio.phase) {
      case QuranAudioPhase.playing || QuranAudioPhase.loading:
        final ayah = audio.ayahNumber;
        unawaited(
          playFrom(audio.surah, ayah == QuranAudio.basmalah ? 1 : ayah),
        );
      case QuranAudioPhase.paused || QuranAudioPhase.failed:
        unawaited(close());
    }
  }

  Future<void> playFrom(Surah surah, int ayahNumber) async {
    final current = state;
    // Basmalah dibacakan sebelum ayat 1, kecuali di Al-Fatihah (sudah menjadi
    // ayat 1) dan At-Taubah.
    final hasBasmalah = surah.number != 1 && surah.number != 9;
    final start = ayahNumber == 1 && hasBasmalah
        ? QuranAudio.basmalah
        : ayahNumber;

    if (current?.surah.number == surah.number && _queue.contains(start)) {
      _setAyah(start);
      await _engine.seekTo(_queue.indexOf(start));
      await _engine.play();
      return;
    }

    final request = ++_request;
    _queue = const [];
    state = QuranAudio(
      surah: surah,
      ayahNumber: start,
      repeatsAyah: current?.repeatsAyah ?? false,
    );

    try {
      // Audio sebelumnya tidak ikut terdengar selama yang baru disiapkan.
      await _engine.pause();
      final reciter = await ref.read(selectedReciterProvider.future);
      final audios =
          await _downloaded(reciter, surah) ??
          await _streamed(reciter, surah, hasBasmalah: hasBasmalah);
      if (request != _request) return;

      final queue = [for (final audio in audios) audio.ayahNumber];
      final index = queue.indexOf(start);
      if (index < 0) throw const ApiException('Audio ayat ini belum tersedia.');

      await _engine.open([for (final audio in audios) audio.url], index: index);
      if (request != _request) return;

      _queue = queue;
      state = state!.copyWith(reciter: reciter.label);
      _applyRepeat();
      await _engine.play();
    } catch (error) {
      if (request != _request || !ref.mounted) return;
      debugPrint('Murottal gagal dimuat: $error');

      _fail(
        error is ApiException
            ? error.message
            : 'Audio gagal dimuat. Periksa koneksi internet.',
      );
    }
  }

  /// Null jika surah ini belum lengkap diunduh.
  Future<List<AyahAudio>?> _downloaded(Reciter reciter, Surah surah) async {
    final downloads = await ref.read(recitationDownloadsProvider.future);
    final item =
        downloads.items[(reciterId: reciter.id, surahNumber: surah.number)];
    if (item == null || !item.isComplete) return null;

    final files = await ref.read(recitationStoreProvider).playlist(item);
    if (files == null) return null;
    return [
      for (final MapEntry(:key, :value) in files.entries)
        AyahAudio(ayahNumber: key, url: value),
    ];
  }

  Future<List<AyahAudio>> _streamed(
    Reciter reciter,
    Surah surah, {
    required bool hasBasmalah,
  }) async {
    final repository = ref.read(quranRepositoryProvider);
    final recitations = await Future.wait([
      repository.getRecitation(reciter.id, surah.number),
      if (hasBasmalah) repository.getRecitation(reciter.id, 1),
    ]);

    return [
      if (hasBasmalah)
        for (final audio in recitations.last.ayahs)
          if (audio.ayahNumber == 1)
            AyahAudio(ayahNumber: QuranAudio.basmalah, url: audio.url),
      ...recitations.first.ayahs,
    ];
  }

  /// Memutar, menjeda, atau mencoba lagi setelah gagal.
  Future<void> toggle() async {
    final audio = state;
    switch (audio?.phase) {
      case QuranAudioPhase.playing:
        await _engine.pause();
      case QuranAudioPhase.paused:
        await _engine.play();
      case QuranAudioPhase.failed:
        final ayah = audio!.ayahNumber;
        await playFrom(audio.surah, ayah == QuranAudio.basmalah ? 1 : ayah);
      case QuranAudioPhase.loading || null:
        return;
    }
  }

  bool get hasPrevious => _neighbour(-1) != null;

  bool get hasNext => _neighbour(1) != null;

  Future<void> previous() => _skip(-1);

  Future<void> next() => _skip(1);

  void toggleRepeat() {
    final audio = state;
    if (audio == null) return;
    state = audio.copyWith(repeatsAyah: !audio.repeatsAyah, error: audio.error);
    _applyRepeat();
  }

  Future<void> close() async {
    _request++;
    _queue = const [];
    state = null;
    await _engine.stop();
  }

  int? _neighbour(int step) {
    final audio = state;
    if (audio == null) return null;
    final index = _queue.indexOf(audio.ayahNumber);
    final target = index + step;
    return index < 0 || target < 0 || target >= _queue.length ? null : target;
  }

  Future<void> _skip(int step) async {
    final target = _neighbour(step);
    if (target == null) return;
    _setAyah(_queue[target]);
    await _engine.seekTo(target);
  }

  void _onSnapshot(AudioSnapshot snapshot) {
    final audio = state;
    // Kabar dari audio lama selama yang baru disiapkan.
    if (audio == null || _queue.isEmpty) return;

    if (snapshot.failed) {
      return _fail('Audio terputus. Periksa koneksi internet.');
    }
    if (snapshot.completed) {
      unawaited(close());
      return;
    }

    if (snapshot.index < _queue.length) _setAyah(_queue[snapshot.index]);
    state = state!.copyWith(
      phase: snapshot.playing
          ? QuranAudioPhase.playing
          : QuranAudioPhase.paused,
      isBuffering: snapshot.buffering,
    );
  }

  void _setAyah(int ayahNumber) {
    if (state!.ayahNumber == ayahNumber) return;
    state = state!.copyWith(ayahNumber: ayahNumber);
    _applyRepeat();
  }

  /// Basmalah pembuka tidak ikut diulang.
  void _applyRepeat() {
    if (_queue.isEmpty) return;
    unawaited(
      _engine.setRepeatOne(
        state!.repeatsAyah && state!.ayahNumber != QuranAudio.basmalah,
      ),
    );
  }

  void _fail(String message) {
    _queue = const [];
    state = state!.copyWith(
      phase: QuranAudioPhase.failed,
      isBuffering: false,
      error: message,
    );
  }
}
