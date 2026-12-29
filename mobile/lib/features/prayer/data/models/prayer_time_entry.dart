import 'prayer_schedule.dart';

class PrayerTimeEntry {
  const PrayerTimeEntry({required this.name, required this.time});

  final String name;

  /// Jam setempat, contoh "11:37".
  final String time;

  static List<PrayerTimeEntry> of(PrayerSchedule schedule) => [
    PrayerTimeEntry(name: 'Subuh', time: schedule.subuh),
    PrayerTimeEntry(name: 'Dzuhur', time: schedule.dzuhur),
    PrayerTimeEntry(name: 'Ashar', time: schedule.ashar),
    PrayerTimeEntry(name: 'Maghrib', time: schedule.maghrib),
    PrayerTimeEntry(name: 'Isya', time: schedule.isya),
  ];

  /// Null jika jam ini tidak dikirim server ("--:--").
  DateTime? on(DateTime day) {
    final [hour, minute] = switch (time.split(':').map(int.tryParse).toList()) {
      [final int hour, final int minute, ...] => [hour, minute],
      _ => [-1, -1],
    };
    if (hour < 0) return null;
    return DateTime(day.year, day.month, day.day, hour, minute);
  }
}

/// Salat berikutnya setelah [now]. Setelah Isya, jawabannya Subuh besok.
({PrayerTimeEntry prayer, DateTime at})? nextPrayer(
  List<PrayerTimeEntry> schedule,
  DateTime now,
) {
  for (final prayer in schedule) {
    final at = prayer.on(now);
    if (at != null && at.isAfter(now)) return (prayer: prayer, at: at);
  }

  if (schedule.isEmpty) return null;
  final first = schedule.first;
  final at = first.on(DateTime(now.year, now.month, now.day + 1));
  return at == null ? null : (prayer: first, at: at);
}

/// Contoh: "42 menit lagi" atau "1 jam 5 menit lagi".
String remainingLabel(Duration remaining) {
  // Dibulatkan ke atas: 30 detik tersisa bukan "0 menit".
  final total = (remaining.inSeconds / 60).ceil();
  final hours = total ~/ 60;
  final minutes = total % 60;

  return [
    if (hours > 0) '$hours jam',
    if (minutes > 0 || hours == 0) '$minutes menit',
    'lagi',
  ].join(' ');
}

/// "KOTA KEDIRI" menjadi "Kota Kediri".
String cityLabel(String city) => city
    .split(' ')
    .map(
      (word) => word.isEmpty
          ? word
          : word[0].toUpperCase() + word.substring(1).toLowerCase(),
    )
    .join(' ');
