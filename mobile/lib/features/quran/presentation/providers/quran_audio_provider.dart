import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/network/api_exception.dart';
import '../../data/models/reciter.dart';
import '../../data/models/surah.dart';
import '../../data/models/surah_recitation.dart';
import '../../data/repositories/quran_audio_engine.dart';
import '../../data/repositories/translation_voice.dart';
import 'quran_provider.dart';
import 'recitation_download_provider.dart';
import 'reciter_provider.dart';
import 'spoken_translation_provider.dart';

final quranAudioEngineProvider = Provider<QuranAudioEngine>((ref) {
  final engine = JustAudioEngine();
  ref.onDispose(engine.dispose);
  return engine;
});

/// Null selama tidak ada murottal yang dibuka.
final quranAudioProvider = NotifierProvider<QuranAudioNotifier, QuranAudio?>(
  QuranAudioNotifier.new,
);

/// Murottal satu surah dari unduhan di HP. Null jika belum lengkap diunduh.
Future<List<AyahAudio>?> downloadedRecitation(
  Ref ref,
  Reciter reciter,
  int surahNumber,
) async {
  final downloads = await ref.read(recitationDownloadsProvider.future);
  final item =
      downloads.items[(reciterId: reciter.id, surahNumber: surahNumber)];
  if (item == null || !item.isComplete) return null;

  final files = await ref.read(recitationStoreProvider).playlist(item);
  if (files == null) return null;
  return [
    for (final MapEntry(:key, :value) in files.entries)
      AyahAudio(ayahNumber: key, url: value),
  ];
}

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
    Surah? surah,
    int? ayahNumber,
    String? reciter,
    QuranAudioPhase? phase,
    bool? isBuffering,
    bool? repeatsAyah,
    String? Function()? translator,
    String? error,
  }) => QuranAudio(
    surah: surah ?? this.surah,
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

/// Satu ayat, atau basmalah pembuka, di dalam bacaan.
typedef _Track = ({Surah surah, int ayah, String url});

/// [track] adalah letak ayatnya di daftar bacaan.
typedef _Clip = ({int track, _Part part});

/// Memutar ayat demi ayat, lalu lanjut ke surah berikutnya sampai An-Nas.
///
/// Surah berikutnya disambung sebelum surah ini habis (lihat [_extend]), supaya
/// bacaan tidak terputus, juga saat layar HP mati.
///
/// Jika terjemahan ikut dibacakan, setiap ayat disusul suara terjemahannya dan
/// jeda singkat. Suaranya diunduh sambil jalan, sehingga daftar di pemutar
/// bertambah sedikit demi sedikit (lihat [_fill]).
class QuranAudioNotifier extends Notifier<QuranAudio?> {
  late QuranAudioEngine _engine;

  /// Isi setiap audio di pemutar. Kosong jika belum siap diputar.
  var _queue = const <_Clip>[];

  /// Surah berikutnya disiapkan saat ayat yang tersisa tinggal sebanyak ini.
  static const _extendAt = 3;

  static const _lastSurah = 114;

  /// Murottal surah yang dibuka beserta surah sambungannya, berurutan.
  var _tracks = const <_Track>[];

  /// Letak yang sedang terdengar di [_tracks].
  var _track = 0;

  /// Permintaan yang sedang menyiapkan surah berikutnya.
  int? _extending;

  /// Alasan surah berikutnya belum dapat disambung. Dicoba lagi di setiap ayat,
  /// dan baru ditampilkan setelah surah ini selesai.
  ({Surah? surah, String message})? _extendError;

  /// True jika terjemahan ikut dibacakan.
  var _withTranslation = false;

  /// Berkas suara terjemahan yang belum dihapus, per letak di [_tracks].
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
    if (!_withTranslation && current != null) {
      final index = _queue.indexWhere((clip) {
        final track = _tracks[clip.track];
        return track.surah.number == surah.number && track.ayah == start;
      });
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
      final withTranslation = await ref.read(spokenTranslationProvider.future);
      final tracks = await _load(reciter, surah);
      if (request != _request) return;

      final index = tracks.indexWhere((track) => track.ayah == start);
      if (index < 0) throw const ApiException('Audio ayat ini belum tersedia.');

      // Ayatnya diputar lebih dulu, sambil terjemahannya disiapkan.
      final first = withTranslation ? index : 0;
      final end = !withTranslation
          ? tracks.length
          : index + (start == QuranAudio.basmalah ? 2 : 1);
      final opening = tracks.take(end).skip(first);
      await _engine.open([
        for (final track in opening) track.url,
      ], index: index - first);
      if (request != _request) return;

      _tracks = tracks;
      _track = index;
      _withTranslation = withTranslation;
      _fillError = null;
      _extendError = null;
      _ranOut = false;
      _queue = [
        for (var track = first; track < first + opening.length; track++)
          (track: track, part: _Part.recitation),
      ];
      state = state!.copyWith(reciter: reciter.label);
      _applyRepeat();
      await _engine.play();
      unawaited(_extend());
      unawaited(_fill());
    } catch (error) {
      if (request != _request || !ref.mounted) return;
      debugPrint('Murottal gagal dimuat: $error');

      _fail(_loadError(error));
    }
  }

  static String _loadError(Object error) => error is ApiException
      ? error.message
      : 'Audio gagal dimuat. Periksa koneksi internet.';

  /// Menyambung surah berikutnya di akhir daftar.
  Future<void> _extend() async {
    final request = _request;
    if (_queue.isEmpty || _extending == request) return;
    if (_track < _tracks.length - _extendAt) return;
    final number = _tracks.last.surah.number + 1;
    if (number > _lastSurah) return;
    _extending = request;
    _extendError = null;

    Surah? surah;
    try {
      surah = await _surah(number);
      final reciter = await ref.read(selectedReciterProvider.future);
      final tracks = await _load(reciter, surah);
      if (request != _request || !ref.mounted || _queue.isEmpty) return;
      if (tracks.isEmpty) {
        throw const ApiException('Audio surah ini belum tersedia.');
      }

      final first = _tracks.length;
      _tracks = [..._tracks, ...tracks];
      // Dengan terjemahan, ayatnya ditambahkan satu per satu.
      if (_withTranslation) return unawaited(_fill());

      _queue = [
        ..._queue,
        for (var track = first; track < _tracks.length; track++)
          (track: track, part: _Part.recitation),
      ];
      _ranOut = false;
      await _engine.append([for (final track in tracks) track.url]);
    } catch (error) {
      if (request != _request || !ref.mounted || _queue.isEmpty) return;
      debugPrint('Surah berikutnya gagal dimuat: $error');

      _extendError = (surah: surah, message: _loadError(error));
      if (_ranOut && _isQueueComplete) _failExtending();
    } finally {
      if (_extending == request) _extending = null;
    }
  }

  Future<Surah> _surah(int number) async {
    final surahs = await ref.read(surahListProvider.future);
    return surahs.firstWhere(
      (surah) => surah.number == number,
      orElse: () => throw const ApiException('Surah ini belum tersedia.'),
    );
  }

  /// True jika semua [_tracks], beserta terjemahannya, sudah ada di pemutar.
  bool get _isQueueComplete =>
      _queue.last.track == _tracks.length - 1 &&
      (!_withTranslation || _queue.last.part == _Part.silence);

  /// Surah ini selesai, tetapi sambungannya gagal. Yang dicoba lagi adalah
  /// surah berikutnya.
  void _failExtending() {
    final (:surah, :message) = _extendError!;
    if (surah != null) {
      state = state!.copyWith(
        surah: surah,
        ayahNumber: _hasBasmalah(surah) ? QuranAudio.basmalah : 1,
      );
    }
    _fail(message);
  }

  /// Menyiapkan terjemahan ayat terakhir di daftar beserta ayat sesudahnya,
  /// sampai satu ayat di depan yang sedang terdengar sudah lengkap.
  Future<void> _fill() async {
    final request = _request;
    if (!_withTranslation || _filling == request) return;
    _filling = request;

    try {
      while (_queue.isNotEmpty && _fillError == null) {
        final last = _queue.last;
        if (last.track > _track + 1) return;
        final track = _tracks[last.track];
        final next = _tracks.elementAtOrNull(last.track + 1);

        // Basmalah pembuka tidak diterjemahkan.
        final isDone =
            last.part == _Part.silence || track.ayah == QuranAudio.basmalah;
        if (isDone && next == null) return;

        String? spoken;
        if (!isDone) {
          spoken = await _voice.fetch(track.surah.number, track.ayah);
          // Berkasnya dibiarkan: permintaan baru bisa sedang memakai nama yang
          // sama, dan folder ini dikosongkan setiap kali murottal dibuka.
          if (request != _request || !ref.mounted) return;
          _spoken[last.track] = spoken;
        }

        // Diisi sebelum pemutar, supaya kabar pertamanya sudah dikenali.
        _queue = [
          ..._queue,
          if (spoken != null) ...[
            (track: last.track, part: _Part.translation),
            (track: last.track, part: _Part.silence),
          ],
          if (next != null) (track: last.track + 1, part: _Part.recitation),
        ];
        _ranOut = false;
        await _engine.append([
          if (spoken != null) ...[spoken, QuranAudioEngine.silence],
          ?next?.url,
        ]);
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

  TranslationVoice get _voice => ref.read(translationVoiceProvider);

  Future<void> _clearSpoken() async {
    if (!_withTranslation) return;
    _withTranslation = false;
    _spoken.clear();
    await _voice.clear();
  }

  /// Murottal satu surah, dari unduhan di HP jika ada.
  Future<List<_Track>> _load(Reciter reciter, Surah surah) async {
    final audios =
        await downloadedRecitation(ref, reciter, surah.number) ??
        await _streamed(reciter, surah, hasBasmalah: _hasBasmalah(surah));
    return [
      for (final audio in audios)
        (surah: surah, ayah: audio.ayahNumber, url: audio.url),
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

  bool get hasPrevious => _queue.isNotEmpty && _track > 0;

  bool get hasNext =>
      _queue.isNotEmpty &&
      (_track < _tracks.length - 1 || _tracks.last.surah.number < _lastSurah);

  Future<void> previous() => _skip(-1);

  Future<void> next() async {
    if (!hasNext || _track < _tracks.length - 1) return _skip(1);

    // Surah berikutnya belum sempat disambung.
    final request = _request;
    try {
      final surah = await _surah(_tracks.last.surah.number + 1);
      if (request == _request) await playFrom(surah, 1);
    } catch (error) {
      if (request == _request && ref.mounted) _fail(_loadError(error));
    }
  }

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

  Future<void> _skip(int step) async {
    final target = _track + step;
    if (_queue.isEmpty || target < 0 || target >= _tracks.length) return;
    if (_withTranslation) {
      final track = _tracks[target];
      return _start(track.surah, track.ayah);
    }

    final index = _indexOf(target);
    _setClip(_queue[index]);
    await _engine.seekTo(index);
  }

  /// Letak pertama satu ayat di pemutar.
  int _indexOf(int track) => _queue.indexWhere((clip) => clip.track == track);

  void _onSnapshot(AudioSnapshot snapshot) {
    final audio = state;
    // Kabar dari audio lama selama yang baru disiapkan.
    if (audio == null || _queue.isEmpty) return;

    if (snapshot.failed) {
      return _fail('Audio terputus. Periksa koneksi internet.');
    }
    if (snapshot.completed) {
      // Kabar lama bisa tiba setelah lanjutannya ditambahkan.
      if (snapshot.index < _queue.length - 1) return;
      if (_isQueueComplete) {
        if (_tracks.last.surah.number == _lastSurah) return unawaited(close());
        if (_extendError != null) return _failExtending();
      } else if (_fillError case final error?) {
        return _fail(error);
      }
      _ranOut = true;
      state = audio.copyWith(isBuffering: true);
      return;
    }

    final clip = _queue.elementAtOrNull(snapshot.index);
    if (clip != null) {
      // Ayat dan terjemahannya diulang bersama, tanpa sempat terdengar ayat
      // berikutnya.
      if (clip.part == _Part.silence && audio.repeatsAyah) {
        final index = _indexOf(clip.track);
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
        ? TranslationVoice.translation.label
        : null;
    final isSameTrack = clip.track == _track;
    if (isSameTrack && audio.translator == translator) return;

    final track = _tracks[clip.track];
    _track = clip.track;
    state = audio.copyWith(
      surah: track.surah,
      ayahNumber: track.ayah,
      translator: () => translator,
    );
    if (isSameTrack) return;
    _applyRepeat();
    _discardBefore(clip.track);
    unawaited(_extend());
    unawaited(_fill());
  }

  /// Suara yang sudah lewat tidak dipakai lagi.
  void _discardBefore(int track) {
    for (final key in _spoken.keys.where((key) => key < track).toList()) {
      unawaited(_voice.discard(_spoken.remove(key)!));
    }
  }

  /// Basmalah pembuka tidak ikut diulang. Dengan terjemahan, pengulangan diatur
  /// di [_onSnapshot].
  void _applyRepeat() {
    if (_queue.isEmpty) return;
    unawaited(
      _engine.setRepeatOne(
        !_withTranslation &&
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
