import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/network/api_exception.dart';
import '../../data/models/indonesian_translation.dart';
import '../../data/models/reciter.dart';
import '../../data/models/surah.dart';
import '../../data/models/surah_recitation.dart';
import '../../data/repositories/quran_audio_engine.dart';
import '../../data/repositories/translation_voice.dart';
import 'quran_provider.dart';
import 'recitation_download_provider.dart';
import 'reciter_provider.dart';
import 'spoken_translation_provider.dart';
import 'translation_provider.dart';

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
    this.translator,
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

  /// Terisi selama terjemahan ayat ini dibacakan, bukan ayatnya.
  final String? translator;

  /// Terisi saat [phase] adalah [QuranAudioPhase.failed].
  final String? error;

  String get verseKey => '${surah.number}:$ayahNumber';

  QuranAudio copyWith({
    int? ayahNumber,
    String? reciter,
    QuranAudioPhase? phase,
    bool? isBuffering,
    bool? repeatsAyah,
    String? Function()? translator,
    String? error,
  }) => QuranAudio(
    surah: surah,
    ayahNumber: ayahNumber ?? this.ayahNumber,
    reciter: reciter ?? this.reciter,
    phase: phase ?? this.phase,
    isBuffering: isBuffering ?? this.isBuffering,
    repeatsAyah: repeatsAyah ?? this.repeatsAyah,
    translator: translator == null ? this.translator : translator(),
    // Kesalahan lama tidak terbawa ke keadaan berikutnya.
    error: error,
  );
}

enum _Part { recitation, translation, silence }

typedef _Clip = ({int ayah, _Part part});

/// Memutar ayat demi ayat sampai akhir surah.
///
/// Jika terjemahan ikut dibacakan, setiap ayat disusul suara terjemahannya dan
/// jeda singkat. Suaranya dibuat sambil jalan, sehingga daftar di pemutar
/// bertambah sedikit demi sedikit (lihat [_fill]).
class QuranAudioNotifier extends Notifier<QuranAudio?> {
  late QuranAudioEngine _engine;

  /// Isi setiap audio di pemutar. Kosong jika belum siap diputar.
  var _queue = const <_Clip>[];

  /// Murottal seluruh surah yang dibuka, berurutan.
  var _ayahs = const <AyahAudio>[];

  /// Terjemahan yang ikut dibacakan. Null jika hanya murottal.
  IndonesianTranslation? _translation;

  /// Berkas suara terjemahan per ayat yang belum dihapus.
  final _spoken = <int, String>{};

  /// Permintaan yang sedang menyiapkan terjemahan.
  int? _filling;

  /// Alasan daftar tidak dapat diteruskan. Baru ditampilkan setelah audio yang
  /// sudah siap selesai, supaya ayat tidak terpotong.
  String? _fillError;

  /// Audio yang sudah siap habis diputar sebelum lanjutannya ada.
  bool _ranOut = false;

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
    ref.listen(spokenTranslationProvider, (previous, next) {
      if (previous?.value != null && previous!.value != next.value) _restart();
    });
    ref.listen(selectedTranslationProvider, (previous, next) {
      if (_translation != null && next.value != _translation) _restart();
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

  /// Susunan audio berubah, jadi ayat yang sama diputar lagi dari awal. Yang
  /// dijeda tetap diam, dan disusun ulang saat dilanjutkan.
  void _restart() {
    final audio = state;
    switch (audio?.phase) {
      case QuranAudioPhase.playing || QuranAudioPhase.loading:
        _queue = const [];
        unawaited(_start(audio!.surah, audio.ayahNumber));
      case QuranAudioPhase.paused:
        _request++;
        _queue = const [];
      case QuranAudioPhase.failed || null:
        return;
    }
  }

  Future<void> playFrom(Surah surah, int ayahNumber) => _start(
    surah,
    ayahNumber == 1 && _hasBasmalah(surah) ? QuranAudio.basmalah : ayahNumber,
  );

  /// Basmalah dibacakan sebelum ayat 1, kecuali di Al-Fatihah (sudah menjadi
  /// ayat 1) dan At-Taubah.
  static bool _hasBasmalah(Surah surah) =>
      surah.number != 1 && surah.number != 9;

  Future<void> _start(Surah surah, int start) async {
    final current = state;

    // Dengan terjemahan, daftar di pemutar hanya memuat beberapa ayat.
    if (_translation == null && current?.surah.number == surah.number) {
      final index = _indexOf(start);
      if (index >= 0) {
        _setClip(_queue[index]);
        await _engine.seekTo(index);
        await _engine.play();
        return;
      }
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
      await _clearSpoken();
      final reciter = await ref.read(selectedReciterProvider.future);
      final translation = await ref.read(spokenTranslationProvider.future)
          ? await ref.read(selectedTranslationProvider.future)
          : null;
      final audios =
          await _downloaded(reciter, surah) ??
          await _streamed(reciter, surah, hasBasmalah: _hasBasmalah(surah));
      if (request != _request) return;

      final index = audios.indexWhere((audio) => audio.ayahNumber == start);
      if (index < 0) throw const ApiException('Audio ayat ini belum tersedia.');

      // Ayatnya diputar lebih dulu, sambil terjemahannya disiapkan.
      final opening = translation == null
          ? audios
          : audios
                .skip(index)
                .take(start == QuranAudio.basmalah ? 2 : 1)
                .toList();
      await _engine.open([
        for (final audio in opening) audio.url,
      ], index: translation == null ? index : 0);
      if (request != _request) return;

      _ayahs = audios;
      _translation = translation;
      _fillError = null;
      _ranOut = false;
      _queue = [
        for (final audio in opening)
          (ayah: audio.ayahNumber, part: _Part.recitation),
      ];
      state = state!.copyWith(reciter: reciter.label);
      _applyRepeat();
      await _engine.play();
      unawaited(_fill());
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

  /// Menyiapkan terjemahan ayat terakhir di daftar beserta ayat sesudahnya,
  /// sampai satu ayat di depan yang sedang terdengar sudah lengkap.
  Future<void> _fill() async {
    final request = _request;
    final translation = _translation;
    if (translation == null || _filling == request) return;
    _filling = request;

    try {
      while (_queue.isNotEmpty && _fillError == null) {
        final last = _queue.last;
        if (last.part == _Part.silence) return;
        final index = _ayahIndex(last.ayah);
        if (index > _ayahIndex(state!.ayahNumber) + 1) return;

        final spoken = await _speak(last.ayah, translation);
        if (request != _request || !ref.mounted) {
          if (spoken != null) unawaited(_voice.discard(spoken));
          return;
        }

        if (spoken != null) _spoken[last.ayah] = spoken;
        final next = _ayahs.elementAtOrNull(index + 1);
        // Diisi sebelum pemutar, supaya kabar pertamanya sudah dikenali.
        _queue = [
          ..._queue,
          if (spoken != null) (ayah: last.ayah, part: _Part.translation),
          (ayah: last.ayah, part: _Part.silence),
          if (next != null) (ayah: next.ayahNumber, part: _Part.recitation),
        ];
        _ranOut = false;
        await _engine.append([?spoken, QuranAudioEngine.silence, ?next?.url]);
        if (request != _request) return;
      }
    } catch (error) {
      if (request != _request || !ref.mounted) return;
      debugPrint('Terjemahan gagal dibacakan: $error');

      _fillError = error is ApiException
          ? error.message
          : 'Terjemahan gagal dibacakan.';
      if (_ranOut) _fail(_fillError!);
    } finally {
      if (_filling == request) _filling = null;
    }
  }

  /// Null jika ayat ini tidak punya terjemahan.
  Future<String?> _speak(int ayah, IndonesianTranslation translation) async {
    final chunk = await ref
        .read(quranRepositoryProvider)
        .getAyahs(state!.surah.number, ayahChunk(ayah), translation);
    final text = chunk
        .where((item) => item.ayahNumber == ayah)
        .firstOrNull
        ?.translation;
    if (text == null || text.isEmpty) return null;
    return _voice.synthesize(text);
  }

  TranslationVoice get _voice => ref.read(translationVoiceProvider);

  Future<void> _clearSpoken() async {
    if (_translation == null) return;
    _translation = null;
    _spoken.clear();
    await _voice.clear();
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
      case QuranAudioPhase.paused when _queue.isEmpty:
        await _start(audio!.surah, audio.ayahNumber);
      case QuranAudioPhase.paused:
        await _engine.play();
      case QuranAudioPhase.failed:
        await _start(audio!.surah, audio.ayahNumber);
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
    await _clearSpoken();
  }

  int _indexOf(int ayah) => _queue.indexWhere((clip) => clip.ayah == ayah);

  int _ayahIndex(int ayah) =>
      _ayahs.indexWhere((audio) => audio.ayahNumber == ayah);

  int? _neighbour(int step) {
    final audio = state;
    if (audio == null || _queue.isEmpty) return null;
    final index = _ayahIndex(audio.ayahNumber);
    return index < 0 || index + step < 0
        ? null
        : _ayahs.elementAtOrNull(index + step)?.ayahNumber;
  }

  Future<void> _skip(int step) async {
    final target = _neighbour(step);
    if (target == null) return;
    if (_translation != null) return _start(state!.surah, target);

    final index = _indexOf(target);
    _setClip(_queue[index]);
    await _engine.seekTo(index);
  }

  void _onSnapshot(AudioSnapshot snapshot) {
    final audio = state;
    // Kabar dari audio lama selama yang baru disiapkan.
    if (audio == null || _queue.isEmpty) return;

    if (snapshot.failed) {
      return _fail('Audio terputus. Periksa koneksi internet.');
    }
    if (snapshot.completed) {
      if (_translation == null || _queue.last.part == _Part.silence) {
        // Kabar lama bisa tiba setelah lanjutannya ditambahkan.
        if (snapshot.index >= _queue.length - 1) unawaited(close());
        return;
      }
      if (snapshot.index < _queue.length - 1) return;
      if (_fillError case final error?) return _fail(error);
      _ranOut = true;
      state = audio.copyWith(isBuffering: true);
      return;
    }

    final clip = _queue.elementAtOrNull(snapshot.index);
    if (clip != null) {
      // Ayat dan terjemahannya diulang bersama, tanpa sempat terdengar ayat
      // berikutnya.
      if (clip.part == _Part.silence && audio.repeatsAyah) {
        final index = _indexOf(clip.ayah);
        _setClip(_queue[index]);
        // Pemutar masih mengirim kabar ini, jadi lompatannya menyusul.
        scheduleMicrotask(() => _engine.seekTo(index));
        return;
      }
      _setClip(clip);
    }
    state = state!.copyWith(
      phase: snapshot.playing
          ? QuranAudioPhase.playing
          : QuranAudioPhase.paused,
      isBuffering: snapshot.buffering,
    );
  }

  void _setClip(_Clip clip) {
    final audio = state!;
    final translator = clip.part == _Part.translation
        ? _translation?.label
        : null;
    if (audio.ayahNumber == clip.ayah && audio.translator == translator) return;

    state = audio.copyWith(ayahNumber: clip.ayah, translator: () => translator);
    if (audio.ayahNumber == clip.ayah) return;
    _applyRepeat();
    _discardBefore(clip.ayah);
    unawaited(_fill());
  }

  /// Satu surah panjang bisa menghasilkan ratusan MB suara, jadi yang sudah
  /// lewat langsung dihapus.
  void _discardBefore(int ayah) {
    for (final key in _spoken.keys.where((key) => key < ayah).toList()) {
      unawaited(_voice.discard(_spoken.remove(key)!));
    }
  }

  /// Basmalah pembuka tidak ikut diulang. Dengan terjemahan, pengulangan diatur
  /// di [_onSnapshot].
  void _applyRepeat() {
    if (_queue.isEmpty) return;
    unawaited(
      _engine.setRepeatOne(
        _translation == null &&
            state!.repeatsAyah &&
            state!.ayahNumber != QuranAudio.basmalah,
      ),
    );
  }

  void _fail(String message) {
    _queue = const [];
    state = state!.copyWith(
      phase: QuranAudioPhase.failed,
      isBuffering: false,
      translator: () => null,
      error: message,
    );
  }
}
