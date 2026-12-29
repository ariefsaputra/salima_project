import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/date_labels.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/mosque_scene.dart';
import '../../../prayer/presentation/providers/hijri_date_provider.dart';

class HomeHeader extends ConsumerWidget {
  const HomeHeader({super.key});

  static String _greeting(int hour) => switch (hour) {
    >= 3 && < 11 => 'Selamat pagi',
    >= 11 && < 15 => 'Selamat siang',
    >= 15 && < 18 => 'Selamat sore',
    _ => 'Selamat malam',
  };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final now = DateTime.now();
    final hijri = ref.watch(hijriDateProvider).value;
    const small = TextStyle(color: Colors.white, fontSize: 13, height: 1.5);

    return SafeArea(
      bottom: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 40),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  padding: const EdgeInsets.all(8),
                  decoration: const BoxDecoration(
                    color: AppColors.warmIvory,
                    shape: BoxShape.circle,
                  ),
                  child: Image.asset(
                    'assets/images/salima_symbol.png',
                    excludeFromSemantics: true,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(_greeting(now.hour), style: small),
                      const Text(
                        'Assalamu\'alaikum',
                        style: TextStyle(
                          fontFamily: AppTypography.headingFont,
                          fontSize: 20,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),
            Text(
              [
                '${dayName(now)}, ${hijri ?? dateLabel(now)}',
                // Tinggi header tetap saat tanggal hijriah belum ada.
                hijri == null ? '' : dateLabel(now),
              ].join('\n'),
              style: small.copyWith(fontWeight: FontWeight.w500),
            ),
          ],
        ),
      ),
    );
  }
}

class HomeHeaderBackground extends StatelessWidget {
  const HomeHeaderBackground({super.key});

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: const BorderRadius.vertical(bottom: Radius.circular(24)),
      child: Stack(
        fit: StackFit.expand,
        children: [
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  AppColors.forestGreen,
                  Color(0xFF2F6F5B),
                  Color(0xFFD9C48A),
                ],
                stops: [0, 0.55, 1],
              ),
            ),
          ),
          const Padding(
            padding: EdgeInsets.only(top: 44, bottom: 40),
            child: MosqueScene(alignment: 0.8, scale: 0.86),
          ),
          // Menjaga teks putih di kiri tetap terbaca di atas gambar.
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  AppColors.forestGreen,
                  AppColors.forestGreen.withValues(alpha: 0.92),
                  AppColors.forestGreen.withValues(alpha: 0),
                ],
                stops: const [0, 0.42, 0.78],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
