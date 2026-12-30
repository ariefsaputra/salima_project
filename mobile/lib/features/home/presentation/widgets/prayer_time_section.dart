import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/widgets/loaded_fade.dart';

import '../../../prayer/data/models/prayer_time_entry.dart';
import '../../../prayer/presentation/providers/hijri_date_provider.dart';
import '../../../prayer/presentation/providers/prayer_provider.dart';
import '../../../prayer/presentation/screens/prayer_schedule_screen.dart';
import '../../../prayer/presentation/widgets/prayer_unavailable.dart';
import '../providers/daily_ayah_provider.dart';
import 'prayer_time_card.dart';

class PrayerTimeSection extends ConsumerWidget {
  const PrayerTimeSection({super.key, this.ambient = kAlwaysCompleteAnimation});

  /// Gerakan lentera di kartu.
  final Animation<double> ambient;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final section = ref
        .watch(todayPrayerScheduleProvider)
        .when(
          loading: () => const Card(
            child: SizedBox(
              height: 116,
              child: Center(child: CircularProgressIndicator()),
            ),
          ),
          error: (_, _) => const PrayerUnavailable(),
          data: (schedule) => PrayerTimeCard(
            ambient: ambient,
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
              ref.invalidate(dailyAyahProvider);
            },
          ),
        );

    return LoadedFade(child: section);
  }
}
