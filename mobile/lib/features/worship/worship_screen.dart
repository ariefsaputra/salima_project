import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_icons.dart';
import '../../core/widgets/menu_card.dart';
import '../dzikir/presentation/dzikir_screen.dart';
import '../hijri/hijri_calendar_screen.dart';
import '../prayer/data/models/prayer_time_entry.dart';
import '../prayer/presentation/providers/prayer_provider.dart';
import '../prayer/presentation/screens/prayer_schedule_screen.dart';
import '../qibla/qibla_screen.dart';

class WorshipScreen extends ConsumerWidget {
  const WorshipScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final schedule = ref.watch(todayPrayerScheduleProvider).value;

    return Scaffold(
      appBar: AppBar(title: const Text('Ibadah')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: [
          MenuCard(
            icon: AppIcons.clock,
            title: 'Jadwal Salat',
            subtitle: schedule == null
                ? 'Waktu salat hari ini'
                : 'Waktu salat hari ini di ${cityLabel(schedule.city)}',
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const PrayerScheduleScreen()),
            ),
          ),
          MenuCard(
            icon: AppIcons.kaaba,
            title: 'Kiblat',
            subtitle: 'Arah kiblat dari lokasi Anda',
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const QiblaScreen()),
            ),
          ),
          MenuCard(
            icon: AppIcons.handsPraying,
            title: 'Dzikir & Doa',
            subtitle: 'Bacaan harian dari hadis sahih, dan tasbih',
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const DzikirScreen()),
            ),
          ),
          MenuCard(
            icon: AppIcons.calendarDots,
            title: 'Kalender Hijriah',
            subtitle: 'Tanggal hijriah, puasa sunnah, dan hari raya',
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const HijriCalendarScreen()),
            ),
          ),
        ],
      ),
    );
  }
}
