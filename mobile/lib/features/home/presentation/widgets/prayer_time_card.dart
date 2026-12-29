import 'dart:async';

import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/mosque_scene.dart';
import '../../../prayer/data/models/prayer_city.dart';
import '../../../prayer/data/models/prayer_time_entry.dart';

/// Salat berikutnya beserta sisa waktunya.
class PrayerTimeCard extends StatefulWidget {
  const PrayerTimeCard({
    super.key,
    required this.schedule,
    this.city = '',
    this.utcOffset = 7,
    this.onTap,
    this.onDayChanged,
  });

  final List<PrayerTimeEntry> schedule;

  /// Kota yang jadwalnya ditampilkan.
  final String city;

  /// Zona waktu [schedule], yang bisa berbeda dari zona waktu HP.
  final int utcOffset;
  final VoidCallback? onTap;

  /// Dipanggil saat tanggal berganti, karena [schedule] hanya untuk satu hari.
  final VoidCallback? onDayChanged;

  @override
  State<PrayerTimeCard> createState() => _PrayerTimeCardState();
}

class _PrayerTimeCardState extends State<PrayerTimeCard> {
  late final Timer _timer;
  late DateTime _now = nowAt(widget.utcOffset);

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) => _tick());
  }

  @override
  void didUpdateWidget(PrayerTimeCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.utcOffset != widget.utcOffset) _now = nowAt(widget.utcOffset);
  }

  void _tick() {
    final now = nowAt(widget.utcOffset);
    if (now.minute == _now.minute && now.hour == _now.hour) return;

    final dayChanged = now.day != _now.day;
    setState(() => _now = now);
    if (dayChanged) widget.onDayChanged?.call();
  }

  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final next = nextPrayer(widget.schedule, _now);
    final text = Theme.of(context).textTheme;
    const strong = TextStyle(
      fontFamily: AppTypography.headingFont,
      fontWeight: FontWeight.w700,
    );

    return Card(
      color: AppColors.cream,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: widget.onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 14, 10, 14),
          child: Row(
            children: [
              const SizedBox(
                width: 58,
                height: 62,
                child: MosqueScene(
                  showGarden: false,
                  scale: 0.92,
                  alignment: 0.47,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Salat Berikutnya', style: text.bodySmall),
                    const SizedBox(height: 2),
                    Text(
                      next?.prayer.name ?? 'Belum tersedia',
                      style: strong.copyWith(
                        fontSize: 20,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    if (widget.city.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(cityLabel(widget.city), style: text.bodySmall),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 8),
              if (next != null)
                Flexible(
                  // Huruf besar mengecil di sini, tidak meluap dari kartu.
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          next.prayer.time,
                          style: strong.copyWith(
                            fontSize: 26,
                            color: AppColors.forestGreen,
                          ),
                        ),
                        Text(
                          remainingLabel(next.at.difference(_now)),
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: AppColors.forestGreen,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              if (widget.onTap != null)
                const Icon(
                  Icons.chevron_right_rounded,
                  color: AppColors.warning,
                ),
            ],
          ),
        ),
      ),
    );
  }
}
