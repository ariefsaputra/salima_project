import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/date_labels.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_icons.dart';
import '../../../../core/theme/app_radius.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/mosque_scene.dart';
import '../../data/models/prayer_city.dart';
import '../../data/models/prayer_schedule.dart';
import '../../data/models/prayer_time_entry.dart';
import '../providers/hijri_date_provider.dart';
import '../providers/prayer_provider.dart';
import '../widgets/prayer_location_notice.dart';
import '../widgets/prayer_reminder_card.dart';
import '../widgets/prayer_unavailable.dart';

class PrayerScheduleScreen extends ConsumerStatefulWidget {
  const PrayerScheduleScreen({super.key});

  @override
  ConsumerState<PrayerScheduleScreen> createState() =>
      _PrayerScheduleScreenState();
}

class _PrayerScheduleScreenState extends ConsumerState<PrayerScheduleScreen> {
  late final Timer _timer;

  @override
  void initState() {
    super.initState();
    // Memindahkan sorotan ke salat berikutnya saat waktunya tiba.
    _timer = Timer.periodic(
      const Duration(seconds: 15),
      (_) => setState(() {}),
    );
  }

  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
  }

  Future<void> _refresh() async {
    ref.invalidate(hijriDateProvider);
    ref.invalidate(todayPrayerScheduleProvider);
    try {
      await ref.read(todayPrayerScheduleProvider.future);
    } catch (_) {
      // Kegagalan sudah ditampilkan oleh layarnya.
    }
  }

  @override
  Widget build(BuildContext context) {
    final schedule = ref.watch(todayPrayerScheduleProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Jadwal Salat')),
      body: RefreshIndicator(
        onRefresh: _refresh,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.only(bottom: 24),
          children: [
            _TodayBanner(schedule: schedule.value),
            const SizedBox(height: 12),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: schedule.when(
                loading: () => const Padding(
                  padding: EdgeInsets.all(40),
                  child: Center(child: CircularProgressIndicator()),
                ),
                error: (_, _) => const PrayerUnavailable(),
                data: (schedule) => _Times(schedule: schedule),
              ),
            ),
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 16),
              child: PrayerLocationNotice(),
            ),
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 16),
              child: PrayerReminderCard(),
            ),
          ],
        ),
      ),
    );
  }
}

class _TodayBanner extends ConsumerWidget {
  const _TodayBanner({required this.schedule});

  /// Null selama jadwal belum dimuat.
  final PrayerSchedule? schedule;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final schedule = this.schedule;
    final now = DateTime.now();
    final hijri = ref.watch(hijriDateProvider).value;
    final text = Theme.of(context).textTheme;

    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [AppColors.warmIvory, AppColors.cream],
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            height: 104,
            child: Stack(
              children: [
                const Positioned.fill(
                  child: MosqueScene(alignment: 0.8, scale: 0.92),
                ),
                if (schedule != null)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 4, 0),
                    child: Row(
                      children: [
                        const Icon(
                          AppIcons.mapPinFill,
                          color: AppColors.forestGreen,
                          size: 20,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            '${cityLabel(schedule.city)} · '
                            '${zoneLabel(schedule.utcOffset)}',
                            style: text.labelLarge,
                          ),
                        ),
                        const RefreshLocationButton(),
                      ],
                    ),
                  ),
              ],
            ),
          ),
          Container(
            color: AppColors.forestGreen,
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Hari ini',
                  style: TextStyle(color: AppColors.softGold, fontSize: 13),
                ),
                const SizedBox(height: 4),
                Text(
                  [dayName(now), hijri ?? dateLabel(now)].join(', '),
                  style: const TextStyle(
                    fontFamily: AppTypography.headingFont,
                    color: Colors.white,
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                if (hijri != null) ...[
                  const SizedBox(height: 2),
                  Text(
                    dateLabel(now),
                    style: const TextStyle(color: Colors.white, fontSize: 13),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Times extends StatelessWidget {
  const _Times({required this.schedule});

  final PrayerSchedule schedule;

  @override
  Widget build(BuildContext context) {
    final next = nextPrayer(
      PrayerTimeEntry.of(schedule),
      nowAt(schedule.utcOffset),
    );
    final rows = [
      ('Subuh', schedule.subuh, AppIcons.sunHorizonFill),
      ('Terbit', schedule.terbit, AppIcons.sun),
      ('Dzuhur', schedule.dzuhur, AppIcons.sunFill),
      ('Ashar', schedule.ashar, AppIcons.cloudSunFill),
      ('Maghrib', schedule.maghrib, AppIcons.moonFill),
      ('Isya', schedule.isya, AppIcons.moonStarsFill),
    ];

    return Column(
      children: [
        for (final (index, (name, time, icon)) in rows.indexed) ...[
          if (index > 0) const Divider(height: 1),
          _TimeRow(
            name: name,
            time: time,
            icon: icon,
            isNext: name == next?.prayer.name,
          ),
        ],
      ],
    );
  }
}

class _TimeRow extends StatelessWidget {
  const _TimeRow({
    required this.name,
    required this.time,
    required this.icon,
    required this.isNext,
  });

  final String name;
  final String time;
  final IconData icon;
  final bool isNext;

  @override
  Widget build(BuildContext context) {
    final style = TextStyle(
      fontSize: 15,
      fontWeight: FontWeight.w600,
      color: isNext ? Colors.white : AppColors.textPrimary,
      fontFeatures: const [FontFeature.tabularFigures()],
    );

    return Semantics(
      selected: isNext,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
        decoration: BoxDecoration(
          color: isNext ? AppColors.forestGreen : null,
          borderRadius: BorderRadius.circular(AppRadius.md),
        ),
        child: Row(
          children: [
            Icon(
              icon,
              size: 22,
              color: isNext ? AppColors.softGold : AppColors.warning,
            ),
            const SizedBox(width: 16),
            Expanded(child: Text(name, style: style)),
            Text(time, style: style),
          ],
        ),
      ),
    );
  }
}
