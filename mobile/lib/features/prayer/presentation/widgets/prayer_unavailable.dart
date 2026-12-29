import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_icons.dart';
import '../providers/prayer_provider.dart';

/// Kartu saat jadwal salat gagal dimuat.
class PrayerUnavailable extends ConsumerWidget {
  const PrayerUnavailable({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final text = Theme.of(context).textTheme;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Jadwal salat belum tersedia', style: text.titleMedium),
            const SizedBox(height: 4),
            const Text('Periksa koneksi internet, lalu coba kembali.'),
            const SizedBox(height: 4),
            TextButton.icon(
              onPressed: () => ref.invalidate(todayPrayerScheduleProvider),
              icon: const Icon(AppIcons.arrowClockwise),
              label: const Text('Coba lagi'),
            ),
          ],
        ),
      ),
    );
  }
}
