import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../prayer/presentation/providers/prayer_provider.dart';
import 'prayer_time_card.dart';

class PrayerTimeSection extends ConsumerWidget {
  const PrayerTimeSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final prayerAsync = ref.watch(todayPrayerScheduleProvider);

    return prayerAsync.when(
      loading: () => const Card(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Center(
            child: CircularProgressIndicator(),
          ),
        ),
      ),
      error: (error, stackTrace) => Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Jadwal sholat belum tersedia',
                style: TextStyle(fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 6),
              const Text(
                'Periksa koneksi internet, lalu coba kembali.',
              ),
              const SizedBox(height: 12),
              TextButton.icon(
                onPressed: () {
                  ref.invalidate(todayPrayerScheduleProvider);
                },
                icon: const Icon(Icons.refresh),
                label: const Text('Coba lagi'),
              ),
            ],
          ),
        ),
      ),
      data: (schedule) {
        return PrayerTimeCard(
          city: schedule.city,
          onDayChanged: () => ref.invalidate(todayPrayerScheduleProvider),
          schedule: [
            PrayerTimeEntry(name: 'Subuh', time: schedule.subuh),
            PrayerTimeEntry(name: 'Dzuhur', time: schedule.dzuhur),
            PrayerTimeEntry(name: 'Ashar', time: schedule.ashar),
            PrayerTimeEntry(name: 'Maghrib', time: schedule.maghrib),
            PrayerTimeEntry(name: 'Isya', time: schedule.isya),
          ],
        );
      },
    );
  }
}
