import 'dart:async';

import 'package:audio_session/audio_session.dart';
import 'package:flutter/foundation.dart';
import 'package:just_audio/just_audio.dart';

/// Keadaan pemutar pada satu saat.
class AudioSnapshot {
  const AudioSnapshot({
    required this.index,
    this.playing = false,
    this.buffering = false,
    this.completed = false,
    this.failed = false,
  });

  /// Urutan audio yang sedang diputar, mulai dari 0.
  final int index;
  final bool playing;
  final bool buffering;

  /// Audio terakhir selesai diputar.
  final bool completed;

  /// Audio tidak dapat dilanjutkan, misalnya karena koneksi terputus.
  final bool failed;
}

/// Pemutar daftar audio. Dipisah agar bisa diganti di pengujian.
abstract class QuranAudioEngine {
  Stream<AudioSnapshot> get snapshots;

  /// Panjang audio yang sedang dibuka, jika sudah diketahui.
  Duration? get duration;

  /// Alamat khusus untuk jeda hening singkat.
  static const silence = 'jeda:';

  /// Menyiapkan [urls] tanpa memutarnya. Melempar jika audio gagal dimuat.
  Future<void> open(List<String> urls, {required int index});

  /// Menambah audio di akhir daftar. Jika daftarnya sudah habis diputar,
  /// pemutaran berlanjut ke audio pertama yang ditambahkan.
  Future<void> append(List<String> urls);

  Future<void> play();

  Future<void> pause();

  Future<void> seekTo(int index);

  Future<void> setRepeatOne(bool enabled);

  Future<void> stop();

  Future<void> dispose();
}

class JustAudioEngine implements QuranAudioEngine {
  final _snapshots = StreamController<AudioSnapshot>.broadcast(sync: true);
  final _subscriptions = <StreamSubscription<Object?>>[];

  /// Baru dibuat saat murottal pertama kali diputar.
  AudioPlayer? _player;

  /// Tujuan lompatan yang sedang berjalan. Sampai selesai, just_audio masih bisa
  /// melaporkan audio yang lama.
  int? _seekTarget;

  @override
  Stream<AudioSnapshot> get snapshots => _snapshots.stream;

  @override
  Duration? get duration => _player?.duration;

  AudioPlayer _ensurePlayer() {
    if (_player case final player?) return player;

    final player = _player = AudioPlayer();
    void emit({bool failed = false}) {
      final state = player.processingState;
      _snapshots.add(
        AudioSnapshot(
          index: _seekTarget ?? player.currentIndex ?? 0,
          playing: player.playing,
          buffering:
              state == ProcessingState.loading ||
              state == ProcessingState.buffering,
          completed: state == ProcessingState.completed,
          failed: failed,
        ),
      );
    }

    _subscriptions.addAll([
      player.playerStateStream.listen((_) => emit()),
      player.currentIndexStream.listen((_) => emit()),
      player.errorStream.listen((error) {
        debugPrint('Murottal terhenti: $error');
        emit(failed: true);
      }),
    ]);
    return player;
  }

  @override
  Future<void> open(List<String> urls, {required int index}) async {
    final player = _ensurePlayer();
    _seekTarget = null;
    // Berhenti saat ada telepon atau suara aplikasi lain, bukan mengecil.
    final session = await AudioSession.instance;
    await session.configure(const AudioSessionConfiguration.speech());

    await player.setAudioSources(_sources(urls), initialIndex: index);
  }

  /// Di Android, just_audio sendiri yang melanjutkan daftar yang sudah habis.
  @override
  Future<void> append(List<String> urls) async =>
      _player?.addAudioSources(_sources(urls));

  static List<AudioSource> _sources(List<String> urls) => [
    for (final url in urls)
      url == QuranAudioEngine.silence
          ? SilenceAudioSource(duration: const Duration(milliseconds: 700))
          : AudioSource.uri(Uri.parse(url)),
  ];

  /// Future dari just_audio baru selesai saat pemutaran berhenti, jadi tidak
  /// ditunggu. Kegagalannya datang lewat [snapshots].
  @override
  Future<void> play() async => unawaited(_player?.play());

  @override
  Future<void> pause() async => _player?.pause();

  @override
  Future<void> seekTo(int index) async {
    _seekTarget = index;
    try {
      await _player?.seek(Duration.zero, index: index);
    } finally {
      if (_seekTarget == index) _seekTarget = null;
    }
  }

  @override
  Future<void> setRepeatOne(bool enabled) async =>
      _player?.setLoopMode(enabled ? LoopMode.one : LoopMode.off);

  @override
  Future<void> stop() async => _player?.stop();

  @override
  Future<void> dispose() async {
    for (final subscription in _subscriptions) {
      await subscription.cancel();
    }
    await _player?.dispose();
    await _snapshots.close();
  }
}
