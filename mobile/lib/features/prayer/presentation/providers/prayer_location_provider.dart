import 'dart:async';
import 'dart:convert';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../data/models/prayer_city.dart';
import '../../data/repositories/device_location.dart';
import '../../data/repositories/prayer_city_finder.dart';

final deviceLocationProvider = Provider<DeviceLocation>(
  (ref) => DeviceLocation(),
);

final prayerCityFinderProvider = Provider<PrayerCityFinder>(
  (ref) => PrayerCityFinder(),
);

final prayerLocationProvider =
    AsyncNotifierProvider<PrayerLocationNotifier, PrayerLocation>(
      PrayerLocationNotifier.new,
    );

class PrayerLocation {
  const PrayerLocation({required this.city, this.isLocated = true, this.issue});

  final PrayerCity city;

  /// False jika [city] hanya kota bawaan, bukan dari lokasi pengguna.
  final bool isLocated;

  /// Kegagalan percobaan terakhir. [city] tetap kota yang terakhir diketahui.
  final LocationIssue? issue;
}

/// Kota untuk jadwal salat, mengikuti lokasi HP.
///
/// Dialog izin muncul sendiri hanya sekali, saat aplikasi pertama dibuka.
/// Setelah itu lokasi diperbarui diam-diam, dan dialog hanya muncul lagi lewat
/// [refresh] dari tombol.
class PrayerLocationNotifier extends AsyncNotifier<PrayerLocation> {
  static const _cityKey = 'salima_prayer_city';
  static const _askedKey = 'salima_prayer_location_asked';
  static const _staleAfter = Duration(minutes: 15);

  Future<PrayerLocation>? _running;
  DateTime? _lastAttempt;

  @override
  Future<PrayerLocation> build() async {
    final lifecycle = AppLifecycleListener(onResume: _onResume);
    ref.onDispose(lifecycle.dispose);

    final prefs = await SharedPreferences.getInstance();
    final saved = _savedCity(prefs);

    if (saved != null) {
      // Kota tersimpan langsung tampil, lalu diganti jika pengguna berpindah.
      Timer.run(() {
        if (ref.mounted) unawaited(refresh());
      });
      return PrayerLocation(city: saved);
    }

    final isFirstTime = !(prefs.getBool(_askedKey) ?? false);
    await prefs.setBool(_askedKey, true);
    return _start(
      ask: isFirstTime,
      previous: const PrayerLocation(
        city: PrayerCity.fallback,
        isLocated: false,
      ),
    );
  }

  /// Dialog izin hanya ditampilkan jika [ask].
  Future<PrayerLocation> refresh({bool ask = false}) async {
    final previous = await future;
    final running = _running;
    if (running != null) {
      final result = await running;
      if (!ask || result.issue == null) return result;
    }

    final result = await _start(ask: ask, previous: state.value ?? previous);
    if (ref.mounted) state = AsyncData(result);
    return result;
  }

  void _onResume() {
    // Dialog izin juga memicu resume, saat pencariannya masih berjalan.
    if (_running != null || !state.hasValue) return;

    final last = _lastAttempt;
    final isStale =
        last == null || DateTime.now().difference(last).abs() > _staleAfter;
    // Pengguna mungkin baru kembali dari pengaturan izin atau GPS.
    if (isStale || state.value?.issue != null) unawaited(refresh());
  }

  Future<PrayerLocation> _start({
    required bool ask,
    required PrayerLocation previous,
  }) async {
    final running = _locate(ask: ask, previous: previous);
    _running = running;
    try {
      return await running;
    } finally {
      _running = null;
      _lastAttempt = DateTime.now();
    }
  }

  Future<PrayerLocation> _locate({
    required bool ask,
    required PrayerLocation previous,
  }) async {
    final device = ref.read(deviceLocationProvider);
    final finder = ref.read(prayerCityFinderProvider);

    PrayerLocation failed(LocationIssue issue) => PrayerLocation(
      city: previous.city,
      isLocated: previous.isLocated,
      issue: issue,
    );

    try {
      final city = await finder.find(await device.current(ask: ask));
      if (city == null) return failed(LocationIssue.outsideIndonesia);

      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_cityKey, jsonEncode(city.toJson()));
      return PrayerLocation(city: city);
    } on LocationException catch (error) {
      // Tanpa dialog, Android tidak membedakan "ditolak" dan "ditolak selamanya".
      final stillForever =
          !ask &&
          error.issue == LocationIssue.denied &&
          previous.issue == LocationIssue.deniedForever;
      return failed(stillForever ? LocationIssue.deniedForever : error.issue);
    } catch (error) {
      debugPrint('Kota dari lokasi gagal dicari: $error');
      return failed(LocationIssue.unavailable);
    }
  }

  static PrayerCity? _savedCity(SharedPreferences prefs) {
    final saved = prefs.getString(_cityKey);
    if (saved == null) return null;
    try {
      return PrayerCity.fromJson(jsonDecode(saved) as Map<String, dynamic>);
    } catch (_) {
      return null;
    }
  }
}
