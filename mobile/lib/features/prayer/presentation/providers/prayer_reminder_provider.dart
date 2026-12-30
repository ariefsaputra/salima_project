import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../../core/storage/json_cache.dart';
import '../../data/models/prayer_city.dart';
import '../../data/models/prayer_schedule.dart';
import '../../data/repositories/reminder_device.dart';
import 'prayer_location_provider.dart';
import 'prayer_provider.dart';

final reminderDeviceProvider = Provider<ReminderDevice>(
  (ref) => ReminderDevice(),
);

/// Null jika HP belum didukung.
final prayerReminderProvider =
    AsyncNotifierProvider<PrayerReminderNotifier, PrayerReminderSettings?>(
      PrayerReminderNotifier.new,
    );

class PrayerReminderSettings {
  const PrayerReminderSettings({
    required this.enabled,
    required this.permissions,
  });

  final bool enabled;
  final ReminderPermissions permissions;
}

/// Pengingat 10 menit sebelum waktu salat, menyala sejak awal.
///
/// Setiap aplikasi dibuka, pengingat dipasang untuk [_horizon] ke depan, jadi
/// tetap muncul walau HP sedang offline atau aplikasi tertutup.
class PrayerReminderNotifier extends AsyncNotifier<PrayerReminderSettings?> {
  static const _enabledKey = 'salima_prayer_reminder';
  static const _askedKey = 'salima_prayer_reminder_asked';
  static const _horizon = Duration(days: 30);
  static const _refetchAfter = Duration(days: 7);

  late PrayerCity _city;
  int _run = 0;

  @override
  Future<PrayerReminderSettings?> build() async {
    final lifecycle = AppLifecycleListener(onResume: _refresh);
    ref.onDispose(lifecycle.dispose);
    final device = ref.watch(reminderDeviceProvider);

    // Dihitung ulang saat kota berganti. Ini juga menunggu dialog izin lokasi
    // selesai, supaya dua dialog tidak muncul bersamaan.
    _city = await ref.watch(
      prayerLocationProvider.selectAsync((location) => location.city),
    );
    final permissions = await device.permissions();
    if (permissions == null) return null;

    final prefs = await SharedPreferences.getInstance();
    final enabled = prefs.getBool(_enabledKey) ?? true;
    if (enabled &&
        !permissions.notifications &&
        !(prefs.getBool(_askedKey) ?? false)) {
      await prefs.setBool(_askedKey, true);
      await device.askNotifications();
    }

    unawaited(_schedule(enabled: enabled));
    return PrayerReminderSettings(enabled: enabled, permissions: permissions);
  }

  Future<void> setEnabled(bool enabled) async {
    final settings = state.value;
    if (settings == null) return;
    state = AsyncData(
      PrayerReminderSettings(
        enabled: enabled,
        permissions: settings.permissions,
      ),
    );
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_enabledKey, enabled);
    if (ref.mounted) await _schedule(enabled: enabled);
  }

  /// Izin mungkin baru diubah di pengaturan HP, dan harinya mungkin berganti.
  Future<void> _refresh() async {
    if (state.value == null) return;
    final permissions = await ref.read(reminderDeviceProvider).permissions();
    final settings = state.value;
    if (!ref.mounted || permissions == null || settings == null) return;

    state = AsyncData(
      PrayerReminderSettings(
        enabled: settings.enabled,
        permissions: permissions,
      ),
    );
    await _schedule(enabled: settings.enabled);
  }

  Future<void> _schedule({required bool enabled}) async {
    // Hanya permintaan terakhir yang berlaku, misalnya jika pengingat dimatikan
    // selama jadwal masih diunduh.
    final run = ++_run;
    final device = ref.read(reminderDeviceProvider);
    final city = _city;

    try {
      if (!enabled) return await device.replace(const []);

      final now = DateTime.now().toUtc();
      final until = now.add(_horizon);
      final days = await _days(city, now, until);
      // Tanpa jadwal baru, pengingat yang sudah terpasang dibiarkan.
      if (run != _run || !ref.mounted || days.isEmpty) return;
      await device.replace(planReminders(days, city, now: now, until: until));
    } catch (error) {
      debugPrint('Pengingat salat gagal dipasang: $error');
    }
  }

  Future<List<PrayerSchedule>> _days(
    PrayerCity city,
    DateTime now,
    DateTime until,
  ) async {
    final offset = Duration(hours: city.utcOffset);
    final first = now.add(offset);
    final last = until.add(offset);

    final months = await Future.wait([
      for (
        var month = DateTime.utc(first.year, first.month);
        !month.isAfter(last);
        month = DateTime.utc(month.year, month.month + 1)
      )
        _month(city, month),
    ]);
    return [for (final days in months) ...days];
  }

  /// Kosong jika bulan ini belum pernah diunduh dan server tidak terjangkau.
  Future<List<PrayerSchedule>> _month(PrayerCity city, DateTime month) async {
    final cache = ref.read(jsonCacheProvider);
    final dio = ref.read(dioProvider);
    final name = '${month.year}-${'${month.month}'.padLeft(2, '0')}';
    final key = 'prayer_${city.id}_$name';

    List<PrayerSchedule> parse(Map<String, dynamic> json) =>
        PrayerSchedule.listFromJson(json, utcOffset: city.utcOffset);

    final cached = await cache.read(key);
    if (cached != null && !cached.isOlderThan(_refetchAfter)) {
      return parse(cached.data);
    }

    try {
      final response = await dio.get<Map<String, dynamic>>(
        'https://api.myquran.com/v3/sholat/jadwal/${city.id}/$name',
      );
      final days = parse(response.data!);
      await cache.write(key, response.data!);
      return days;
    } catch (error) {
      debugPrint('Jadwal salat $name gagal diunduh: $error');
      return cached == null ? const [] : parse(cached.data);
    }
  }
}
