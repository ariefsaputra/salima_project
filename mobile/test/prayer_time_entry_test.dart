import 'package:flutter_test/flutter_test.dart';
import 'package:salima/features/prayer/data/models/prayer_time_entry.dart';
import 'package:salima/features/prayer/presentation/providers/hijri_date_provider.dart';

void main() {
  const schedule = [
    PrayerTimeEntry(name: 'Subuh', time: '03:53'),
    PrayerTimeEntry(name: 'Dzuhur', time: '--:--'),
    PrayerTimeEntry(name: 'Isya', time: '19:10'),
  ];

  test('salat berikutnya', () {
    final day = nextPrayer(schedule, DateTime(2026, 12, 29, 10))!;
    // Jam yang tidak dikirim server dilewati.
    expect(day.prayer.name, 'Isya');

    final night = nextPrayer(schedule, DateTime(2026, 12, 31, 20))!;
    expect(night.prayer.name, 'Subuh');
    expect(night.at, DateTime(2027, 1, 1, 3, 53));

    expect(nextPrayer(const [], DateTime(2026)), isNull);
  });

  test('sisa waktu', () {
    expect(remainingLabel(const Duration(seconds: 30)), '1 menit lagi');
    expect(remainingLabel(const Duration(minutes: 42)), '42 menit lagi');
    expect(remainingLabel(const Duration(minutes: 60)), '1 jam lagi');
    expect(remainingLabel(const Duration(minutes: 65)), '1 jam 5 menit lagi');
  });

  test('tanggal hijriah', () {
    expect(
      parseHijriDate({
        'status': true,
        'data': {
          'hijr': {'day': 20, 'monthName': 'Rajab', 'year': 1448},
        },
      }),
      '20 Rajab 1448 H',
    );
    expect(parseHijriDate({'status': false}), isNull);
    expect(parseHijriDate(null), isNull);
  });
}
