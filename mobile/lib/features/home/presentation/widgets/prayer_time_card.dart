import 'dart:async';

import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_icons.dart';
import '../../../../core/theme/app_radius.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/pressable_card.dart';
import '../../../prayer/data/models/prayer_city.dart';
import '../../../prayer/data/models/prayer_time_entry.dart';
import 'lantern_art.dart';

/// Salat berikutnya beserta sisa waktunya.
class PrayerTimeCard extends StatefulWidget {
  const PrayerTimeCard({
    super.key,
    required this.schedule,
    this.city = '',
    this.utcOffset = 7,
    this.onTap,
    this.onDayChanged,
    this.ambient = kAlwaysCompleteAnimation,
  });

  final List<PrayerTimeEntry> schedule;

  /// Kota yang jadwalnya ditampilkan.
  final String city;

  /// Zona waktu [schedule], yang bisa berbeda dari zona waktu HP.
  final int utcOffset;
  final VoidCallback? onTap;

  /// Dipanggil saat tanggal berganti, karena [schedule] hanya untuk satu hari.
  final VoidCallback? onDayChanged;

  /// Gerakan lentera.
  final Animation<double> ambient;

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

    return PressableCard(
      onTap: widget.onTap,
      gradient: const LinearGradient(
        colors: [Color(0xFFFDF7E8), Color(0xFFFBF6E6), Color(0xFFD9EBDC)],
        stops: [0, 0.55, 1],
      ),
      child: Stack(
        children: [
          Positioned(
            left: 0,
            top: 0,
            bottom: 0,
            width: 88,
            child: LanternArt(ambient: widget.ambient),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(96, 16, 8, 16),
            child: Row(
              children: [
                Expanded(
                  flex: 11,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Waktu Salat Berikutnya', style: text.bodySmall),
                      const SizedBox(height: 2),
                      Text(
                        next?.prayer.name ?? 'Belum tersedia',
                        style: strong.copyWith(
                          fontSize: next == null ? 16 : 24,
                          height: 1.2,
                          color: AppColors.forestGreen,
                        ),
                      ),
                      if (widget.city.isNotEmpty) ...[
                        const SizedBox(height: 2),
                        Text(cityLabel(widget.city), style: text.bodySmall),
                      ],
                    ],
                  ),
                ),
                if (next != null) ...[
                  Container(
                    width: 1,
                    height: 56,
                    margin: const EdgeInsets.symmetric(horizontal: 8),
                    color: AppColors.sage,
                  ),
                  Expanded(
                    flex: 10,
                    // Huruf besar mengecil di sini, tidak meluap dari kartu.
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Column(
                        children: [
                          Text(
                            next.prayer.time,
                            style: strong.copyWith(
                              fontSize: 30,
                              height: 1.2,
                              color: AppColors.forestGreen,
                            ),
                          ),
                          const SizedBox(height: 6),
                          _RemainingPill(
                            remainingLabel(next.at.difference(_now)),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
                if (widget.onTap != null)
                  const Icon(
                    AppIcons.caretRight,
                    size: 20,
                    color: AppColors.forestGreen,
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Sisa waktu, yang berganti dengan halus setiap menit.
class _RemainingPill extends StatelessWidget {
  const _RemainingPill(this.label);

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: const Color(0xFFBFDCC5),
        borderRadius: BorderRadius.circular(AppRadius.pill),
      ),
      child: AnimatedSwitcher(
        duration: const Duration(milliseconds: 400),
        transitionBuilder: (child, animation) => FadeTransition(
          opacity: animation,
          child: SlideTransition(
            position: animation.drive(
              Tween(begin: const Offset(0, 0.4), end: Offset.zero),
            ),
            child: child,
          ),
        ),
        child: Text(
          label,
          key: ValueKey(label),
          style: const TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: AppColors.forestGreen,
          ),
        ),
      ),
    );
  }
}
