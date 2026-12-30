import 'dart:async';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../../core/network/api_exception.dart';
import '../../../../core/network/network_status.dart';
import '../../data/models/recitation_download.dart';
import '../../data/models/reciter.dart';
import '../../data/models/surah.dart';
import '../../data/repositories/recitation_store.dart';
import 'quran_provider.dart';

final recitationStoreProvider = Provider<RecitationStore>(
  (ref) => RecitationStore(),
);

final recitationDownloadsProvider =
    AsyncNotifierProvider<RecitationDownloadsNotifier, RecitationDownloads>(
      RecitationDownloadsNotifier.new,
    );

class RecitationDownloads {
  const RecitationDownloads({
    this.items = const {},
    this.waiting = const {},
    this.active,
    this.errors = const {},
    this.wifiOnly = true,
  });

  final Map<DownloadKey, RecitationDownload> items;

  /// Diminta pengguna, tetapi belum mulai.
  final Set<DownloadKey> waiting;

  /// Sedang diunduh.
  final DownloadKey? active;

  /// Alasan unduhan terakhir berhenti.
  final Map<DownloadKey, String> errors;
  final bool wifiOnly;

  int get bytes => items.values.fold(0, (sum, item) => sum + item.bytes);

  RecitationDownloads copyWith({
    Map<DownloadKey, RecitationDownload>? items,
    Set<DownloadKey>? waiting,
    DownloadKey? Function()? active,
    Map<DownloadKey, String>? errors,
    bool? wifiOnly,
  }) => RecitationDownloads(
    items: items ?? this.items,
    waiting: waiting ?? this.waiting,
    active: active == null ? this.active : active(),
    errors: errors ?? this.errors,
    wifiOnly: wifiOnly ?? this.wifiOnly,
  );
}

/// Unduhan murottal pilihan pengguna, satu surah pada satu waktu.
///
/// Ketentuan Quran Foundation 3.1 mewajibkan daftar berkasnya dicocokkan lagi
/// paling lama setiap 7 hari selama ada koneksi: berkas yang ditarik dihapus,
/// dan yang URL-nya berubah diganti.
/// https://api-docs.quran.foundation/legal/developer-terms/
class RecitationDownloadsNotifier extends AsyncNotifier<RecitationDownloads> {
  static const _wifiOnlyKey = 'salima_download_wifi_only';
  static const _checkAfter = Duration(days: 3);

  late RecitationStore _store;

  /// Pekerjaan berkas berjalan satu per satu.
  Future<void> _work = Future.value();

  /// Pekerjaan yang sedang berjalan, termasuk pencocokan berkala.
  DownloadKey? _current;
  CancelToken _cancel = CancelToken();
  bool _isChecking = false;

  RecitationDownloads get _state => state.requireValue;

  @override
  Future<RecitationDownloads> build() async {
    _store = ref.watch(recitationStoreProvider);
    final lifecycle = AppLifecycleListener(
      onResume: () => unawaited(checkOld()),
    );
    ref.onDispose(lifecycle.dispose);
    ref.onDispose(() => _cancel.cancel());

    var items = const <RecitationDownload>[];
    var wifiOnly = true;
    // Murottal tetap harus bisa diputar jika unduhannya tidak terbaca.
    try {
      final prefs = await SharedPreferences.getInstance();
      wifiOnly = prefs.getBool(_wifiOnlyKey) ?? true;
      items = await _store.readAll();
    } catch (error) {
      debugPrint('Unduhan murottal tidak terbaca: $error');
    }

    // Setelah keadaan awal ini terpasang.
    Timer.run(() => unawaited(checkOld()));
    return RecitationDownloads(
      items: {for (final item in items) item.key: item},
      wifiOnly: wifiOnly,
    );
  }

  Future<void> setWifiOnly(bool value) async {
    state = AsyncData((await future).copyWith(wifiOnly: value));
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_wifiOnlyKey, value);
  }

  /// Memulai atau melanjutkan unduhan.
  Future<void> download(Surah surah, Reciter reciter) async {
    await future;
    final key = (reciterId: reciter.id, surahNumber: surah.number);
    await _enqueue(
      _state.items[key] ??
          RecitationDownload(
            reciter: reciter,
            surahNumber: surah.number,
            surahName: surah.nameLatin,
            ayahCount: surah.numberOfAyahs,
            total: surah.numberOfAyahs + (_hasBasmalah(surah.number) ? 1 : 0),
          ),
    );
  }

  Future<void> resume(DownloadKey key) async {
    if (_state.items[key] case final item?) await _enqueue(item);
  }

  Future<void> _enqueue(RecitationDownload item) {
    final key = item.key;
    if (_state.waiting.contains(key) || _state.active == key) {
      return Future.value();
    }
    state = AsyncData(
      _state.copyWith(
        items: {..._state.items, key: item},
        waiting: {..._state.waiting, key},
        errors: {..._state.errors}..remove(key),
      ),
    );
    return _run(() => _download(key));
  }

  /// Membatalkan unduhan jika masih berjalan, lalu menghapus berkasnya.
  Future<void> remove(DownloadKey key) {
    state = AsyncData(
      _state.copyWith(
        items: {..._state.items}..remove(key),
        waiting: {..._state.waiting}..remove(key),
        errors: {..._state.errors}..remove(key),
      ),
    );
    if (_current == key) _cancel.cancel();

    return _run(() async {
      // Mungkin sudah diminta lagi selama menunggu giliran.
      if (!_state.items.containsKey(key)) await _store.delete(key);
    });
  }

  /// Mencocokkan unduhan lama dengan server.
  Future<void> checkOld() async {
    if (_isChecking || !ref.mounted || !state.hasValue) return;
    _isChecking = true;
    try {
      for (final key in _state.items.keys.toList()) {
        await _run(() => _check(key));
        if (!ref.mounted) return;
      }
    } catch (error) {
      // Tanpa koneksi, unduhan lama tetap boleh dipakai.
      debugPrint('Unduhan murottal belum dicocokkan: $error');
    } finally {
      _isChecking = false;
    }
  }

  Future<void> _run(Future<void> Function() job) {
    final result = _work.then((_) => ref.mounted ? job() : null);
    _work = result.then((_) {}, onError: (_) {});
    return result;
  }

  Future<void> _download(DownloadKey key) async {
    // Dibatalkan sebelum gilirannya.
    if (!_state.waiting.contains(key)) return;
    _begin(key);
    state = AsyncData(
      _state.copyWith(
        waiting: {..._state.waiting}..remove(key),
        active: () => key,
        errors: {..._state.errors}..remove(key),
      ),
    );

    String? problem;
    try {
      final item = _state.items[key]!;
      await _requireNetwork();
      final targets = await _targets(key);
      if (targets.keys.where((ayah) => ayah > 0).length < item.ayahCount) {
        throw const ApiException('Murottal surah ini belum bisa diunduh.');
      }
      await _sync(key, targets);
    } catch (error) {
      debugPrint('Unduhan murottal berhenti: $error');
      problem = switch (error) {
        ApiException(:final message) => message,
        FileSystemException() =>
          'Berkas tidak dapat disimpan. Periksa sisa memori HP.',
        // Dio membungkus kegagalan menulis berkas.
        DioException(error: FileSystemException()) =>
          'Berkas tidak dapat disimpan. Periksa sisa memori HP.',
        _ => 'Unduhan terputus. Periksa koneksi internet.',
      };
    }
    _current = null;
    if (!ref.mounted) return;

    state = AsyncData(
      _state.copyWith(
        active: () => null,
        errors: {
          ..._state.errors,
          if (problem != null && _state.items.containsKey(key)) key: problem,
        },
      ),
    );
  }

  Future<void> _check(DownloadKey key) async {
    final item = _state.items[key];
    final oldest = DateTime.now().subtract(_checkAfter);
    if (item == null || (item.checkedAt?.isAfter(oldest) ?? false)) return;
    _begin(key);
    try {
      final targets = await _targets(key);
      if (!_isWanted(key)) return;
      if (targets.keys.every((ayah) => ayah == 0)) {
        // Qari atau surah ini sudah ditarik.
        state = AsyncData(
          _state.copyWith(items: {..._state.items}..remove(key)),
        );
        return await _store.delete(key);
      }
      // Unduhan yang belum selesai hanya dilanjutkan oleh pengguna.
      await _sync(key, targets, downloads: item.isComplete);
    } finally {
      _current = null;
    }
  }

  void _begin(DownloadKey key) {
    _current = key;
    _cancel = CancelToken();
  }

  bool _isWanted(DownloadKey key) =>
      ref.mounted && !_cancel.isCancelled && _state.items.containsKey(key);

  /// URL terbaru per nomor ayat.
  Future<Map<int, String>> _targets(DownloadKey key) async {
    final repository = ref.read(quranRepositoryProvider);
    final ayahs = await repository.getDownloadableAudio(
      key.reciterId,
      key.surahNumber,
    );
    final opening = _hasBasmalah(key.surahNumber) && ayahs.isNotEmpty
        ? await repository.getDownloadableAudio(key.reciterId, 1)
        : const <Never>[];

    return {
      for (final audio in opening)
        if (audio.ayahNumber == 1) 0: audio.url,
      for (final audio in ayahs) audio.ayahNumber: audio.url,
    };
  }

  /// Menyamakan berkas di HP dengan [targets].
  Future<void> _sync(
    DownloadKey key,
    Map<int, String> targets, {
    bool downloads = true,
  }) async {
    if (!_isWanted(key)) return;
    var item = _state.items[key]!;
    final files = {...item.files};
    var bytes = item.bytes;

    Future<void> save({DateTime? checkedAt}) async {
      item = item.copyWith(
        total: item.ayahCount + (targets.containsKey(0) ? 1 : 0),
        files: {...files},
        bytes: bytes,
        checkedAt: checkedAt,
      );
      await _store.save(item);
      if (!_isWanted(key)) return;
      state = AsyncData(_state.copyWith(items: {..._state.items, key: item}));
    }

    for (final MapEntry(key: ayah, value: url) in item.files.entries) {
      final removed = !targets.containsKey(ayah);
      if (!removed && (downloads || targets[ayah] == url)) continue;
      bytes -= await _store.size(key, ayah);
      await _store.deleteAyah(key, ayah);
      files.remove(ayah);
    }
    await save();

    if (downloads) {
      for (final ayah in targets.keys.toList()..sort()) {
        final url = targets[ayah]!;
        final oldSize = await _store.size(key, ayah);
        if (files[ayah] == url && oldSize > 0) continue;

        await _requireNetwork();
        if (!_isWanted(key)) return;
        final size = await _store.fetch(key, ayah, url, cancelToken: _cancel);
        // Berkas yang belum tercatat belum ikut dihitung.
        bytes += size - (files.containsKey(ayah) ? oldSize : 0);
        files[ayah] = url;
        await save();
        if (!_isWanted(key)) return;
      }
    }
    await save(checkedAt: DateTime.now());
  }

  Future<void> _requireNetwork() async {
    if (!_state.wifiOnly) return;
    if (await ref.read(networkStatusProvider).isOnWifi()) return;
    throw const ApiException(
      'Tidak ada Wi-Fi. Sambungkan ke Wi-Fi, atau izinkan data seluler di '
      'Pengaturan, Murottal offline.',
    );
  }

  /// Al-Fatihah memuat basmalah sebagai ayat 1, dan At-Taubah tanpa basmalah.
  static bool _hasBasmalah(int surahNumber) =>
      surahNumber != 1 && surahNumber != 9;
}
