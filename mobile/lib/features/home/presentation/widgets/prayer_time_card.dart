
import 'dart:async';
// import 'dart:ui';
import 'package:flutter/material.dart';
import '../../../../core/theme/app_colors.dart';

class PrayerTimeEntry {
  final String name;
  final String time;

  const PrayerTimeEntry({
    required this.name,
    required this.time,
  });
}

class PrayerTimeCard extends StatefulWidget {
  final List<PrayerTimeEntry> schedule;
  final bool isPreview;

  /// Kota yang jadwalnya ditampilkan.
  final String city;

  /// Dipanggil saat tanggal berganti, karena [schedule] hanya untuk satu hari.
  final VoidCallback? onDayChanged;

  const PrayerTimeCard({
    super.key,
    required this.schedule,
    this.isPreview = false,
    this.city = '',
    this.onDayChanged,
  });

  @override
  State<PrayerTimeCard> createState() => _PrayerTimeCardState();
}

class _PrayerTimeCardState extends State<PrayerTimeCard> {
  Timer? _timer;
  DateTime _now = DateTime.now();

  @override
  void initState() {
    super.initState();

    _timer = Timer.periodic(
      const Duration(seconds: 1),
          (_) {
        if (mounted) {
          final previousDay = _now.day;
          setState(() {
            _now = DateTime.now();
          });
          if (_now.day != previousDay) widget.onDayChanged?.call();
        }
      },
    );
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  DateTime _getPrayerDate(
      PrayerTimeEntry prayer, {
        bool tomorrow = false,
      }) {
    final parts = prayer.time.split(':');

    return DateTime(
      _now.year,
      _now.month,
      _now.day + (tomorrow ? 1 : 0),
      int.parse(parts[0]),
      int.parse(parts[1]),
    );
  }

  DateTime? _getNextPrayerTime() {
    if (widget.schedule.isEmpty) return null;

    for (final prayer in widget.schedule) {
      final prayerDate = _getPrayerDate(prayer);

      if (prayerDate.isAfter(_now)) {
        return prayerDate;
      }
    }

    // Semua waktu salat hari ini sudah lewat.
    // Waktu berikutnya adalah Subuh besok.
    return _getPrayerDate(
      widget.schedule.first,
      tomorrow: true,
    );
  }

  PrayerTimeEntry? _getNextPrayer() {
    if (widget.schedule.isEmpty) return null;

    for (final prayer in widget.schedule) {
      if (_getPrayerDate(prayer).isAfter(_now)) {
        return prayer;
      }
    }

    return widget.schedule.first;
  }

  String _formatCountdown() {
    final nextTime = _getNextPrayerTime();

    if (nextTime == null) return '--:--:--';

    final difference = nextTime.difference(_now);

    final hours = difference.inHours;
    final minutes = difference.inMinutes.remainder(60);
    final seconds = difference.inSeconds.remainder(60);

    return [
      hours.toString().padLeft(2, '0'),
      minutes.toString().padLeft(2, '0'),
      seconds.toString().padLeft(2, '0'),
    ].join(':');
  }

  String _getNextPrayerLabel() {
    final nextPrayer = _getNextPrayer();

    if (nextPrayer == null) return 'Belum tersedia';

    return nextPrayer.name;
  }

  String _getNextPrayerSchedule() {
    final nextPrayer = _getNextPrayer();

    return nextPrayer?.time ?? '--:--';
  }

  @override
  Widget build(BuildContext context) {
    final nextPrayer = _getNextPrayer();

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppColors.forestGreen,
        borderRadius: BorderRadius.circular(22),
        boxShadow: [
          BoxShadow(
            color: AppColors.forestGreen.withValues(alpha: 0.12),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Card header
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'WAKTU SALAT BERIKUTNYA',
                style: TextStyle(
                  fontFamily: 'Inter',
                  fontSize: 10,
                  fontWeight: FontWeight.w600,
                  color: AppColors.softGold,
                  letterSpacing: 1.1,
                ),
              ),
              const Icon(
                Icons.mosque_outlined,
                color: AppColors.softGold,
                size: 22,
              ),
            ],
          ),

          const SizedBox(height: 22),

          // Next prayer and countdown
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _getNextPrayerLabel(),
                      style: const TextStyle(
                        fontFamily: 'PlusJakartaSans',
                        fontSize: 25,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      [
                        'Pukul ${_getNextPrayerSchedule()}',
                        if (widget.city.isNotEmpty) widget.city,
                      ].join(' · '),
                      style: const TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 12,
                        color: AppColors.sage,
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(width: 8),

              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    _formatCountdown(),
                    style: const TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 20,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                      fontFeatures: [
                        FontFeature.tabularFigures(),
                      ],
                    ),
                  ),
                  const SizedBox(height: 5),
                  const Text(
                    'Menuju waktu salat',
                    style: TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 10,
                      color: AppColors.sage,
                    ),
                  ),
                ],
              ),
            ],
          ),

          const SizedBox(height: 22),

          // Schedule divider
          Container(
            height: 1,
            color: Colors.white.withValues(alpha: 0.15),
          ),

          const SizedBox(height: 18),

          // Five prayer schedules
          Row(
            children: widget.schedule.map((prayer) {
              final isNext = nextPrayer?.name == prayer.name;

              return Expanded(
                child: Column(
                  children: [
                    Text(
                      prayer.name,
                      style: TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 10,
                        fontWeight: isNext
                            ? FontWeight.w700
                            : FontWeight.w400,
                        color: isNext
                            ? AppColors.softGold
                            : Colors.white,
                      ),
                    ),

                    const SizedBox(height: 7),

                    Text(
                      prayer.time,
                      style: TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: isNext
                            ? AppColors.softGold
                            : AppColors.sage,
                      ),
                    ),

                    const SizedBox(height: 8),

                    AnimatedContainer(
                      duration: const Duration(milliseconds: 250),
                      width: isNext ? 20 : 4,
                      height: 3,
                      decoration: BoxDecoration(
                        color: isNext
                            ? AppColors.softGold
                            : Colors.transparent,
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                  ],
                ),
              );
            }).toList(),
          ),

          if (widget.isPreview) ...[
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.symmetric(
                horizontal: 10,
                vertical: 7,
              ),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.10),
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Row(
                children: [
                  Icon(
                    Icons.info_outline,
                    color: AppColors.softGold,
                    size: 14,
                  ),
                  SizedBox(width: 7),
                  Expanded(
                    child: Text(
                      'Preview • Jadwal belum terhubung ke lokasi',
                      style: TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 9,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}
