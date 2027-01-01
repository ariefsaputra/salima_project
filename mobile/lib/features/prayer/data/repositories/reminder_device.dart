import 'package:flutter/services.dart';

import '../models/prayer_city.dart';
import '../models/prayer_schedule.dart';
import '../models/prayer_time_entry.dart';

/// Satu salat yang perlu diingatkan. Jarak 10 menitnya diatur di
/// `PrayerReminders.kt`.
class PrayerReminder {
  const PrayerReminder({
    required this.at,
    required this.name,
    required this.detail,
  });

  /// Saat waktu salat masuk, dalam UTC.
  final DateTime at;
  final String name;

  /// Contoh: "Pukul 15:05 WIB di Kota Kediri".
  final String detail;
}

/// Pengingat untuk salat setelah [now] sampai sebelum [until], keduanya UTC.
List<PrayerReminder> planReminders(
  List<PrayerSchedule> days,
  PrayerCity city, {
  required DateTime now,
  required DateTime until,
}) {
  final place = '${zoneLabel(city.utcOffset)} di ${cityLabel(city.name)}';
  final reminders = <PrayerReminder>[];

  for (final day in days) {
    final date = DateTime.parse(day.date);
    for (final prayer in PrayerTimeEntry.of(day)) {
      final local = prayer.on(date);
      if (local == null) continue;
      // Jam jadwal adalah jam di kota itu, bukan jam HP.
      final at = DateTime.utc(
        local.year,
        local.month,
        local.day,
        local.hour - city.utcOffset,
        local.minute,
      );
      if (!at.isAfter(now) || !at.isBefore(until)) continue;
      reminders.add(
        PrayerReminder(
          at: at,
          name: prayer.name,
          detail: 'Pukul ${prayer.time} $place',
        ),
      );
    }
  }
  return reminders;
}

/// `autostart` adalah izin "Mulai otomatis" di HP Xiaomi, dan null di HP lain.
typedef ReminderPermissions = ({
  bool notifications,
  bool exact,
  bool? autostart,
});

/// Alarm dan notifikasi HP lewat `PrayerReminderPlugin.kt`.
class ReminderDevice {
  static const _methods = MethodChannel('salima/prayer_reminder');

  /// Null di platform selain Android, yang belum didukung.
  Future<ReminderPermissions?> permissions() async {
    try {
      final status = await _methods.invokeMapMethod<String, bool?>('status');
      return (
        notifications: status!['notifications']!,
        exact: status['exact']!,
        autostart: status['autostart'],
      );
    } on MissingPluginException {
      return null;
    }
  }

  /// Mengganti semua pengingat. Daftar kosong mematikannya.
  Future<void> replace(List<PrayerReminder> reminders) =>
      _methods.invokeMethod('replace', [
        for (final reminder in reminders)
          {
            'at': reminder.at.millisecondsSinceEpoch,
            'name': reminder.name,
            'detail': reminder.detail,
          },
      ]);

  Future<void> askNotifications() => _methods.invokeMethod('askNotifications');

  Future<void> openNotificationSettings() =>
      _methods.invokeMethod('openNotificationSettings');

  Future<void> openAlarmSettings() =>
      _methods.invokeMethod('openAlarmSettings');

  Future<void> openAutostartSettings() =>
      _methods.invokeMethod('openAutostartSettings');

  Future<void> openAppSettings() => _methods.invokeMethod('openAppSettings');
}
