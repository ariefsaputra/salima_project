import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../prayer/data/models/prayer_time_entry.dart';
import '../../../prayer/presentation/providers/hijri_date_provider.dart';
import '../../../prayer/presentation/providers/prayer_provider.dart';
import '../../../prayer/presentation/screens/prayer_schedule_screen.dart';
import '../../../prayer/presentation/widgets/prayer_unavailable.dart';
import 'prayer_time_card.dart';

class PrayerTimeSection extends ConsumerWidget {
  const PrayerTimeSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ref
        .watch(todayPrayerScheduleProvider)
        .when(
          loading: () => const Card(
            child: SizedBox(
              height: 92,
              child: Center(child: CircularProgressIndicator()),
            ),
          ),
          error: (_, _) => const PrayerUnavailable(),
          data: (schedule) => PrayerTimeCard(
            city: schedule.city,
            utcOffset: schedule.utcOffset,
            schedule: PrayerTimeEntry.of(schedule),
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const PrayerScheduleScreen()),
            ),
            onDayChanged: () {
              ref.invalidate(todayPrayerScheduleProvider);
              ref.invalidate(hijriDateProvider);
            },
          ),
        );
  }
}
