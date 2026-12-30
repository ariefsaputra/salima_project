import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/date_labels.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/mosque_scene.dart';
import '../../../prayer/presentation/providers/hijri_date_provider.dart';
import 'sky_scene.dart';

class HomeHeader extends ConsumerWidget {
  const HomeHeader({super.key, required this.now});

  final DateTime now;

  static String _greeting(int hour) => switch (hour) {
    >= 3 && < 11 => 'Selamat pagi',
    >= 11 && < 15 => 'Selamat siang',
    >= 15 && < 18 => 'Selamat sore',
    _ => 'Selamat malam',
  };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final hijri = ref.watch(hijriDateProvider).value;
    const small = TextStyle(color: Colors.white, fontSize: 13, height: 1.5);

    return SafeArea(
      bottom: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 36),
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
                    cacheHeight: 120,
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

/// Langit menurut waktu, dengan masjid yang naik saat Beranda dibuka dan
/// bergerak lebih lambat dari isi layar saat digulir.
class HomeHeaderBackground extends StatelessWidget {
  const HomeHeaderBackground({
    super.key,
    required this.hour,
    required this.entrance,
    required this.ambient,
    required this.scroll,
  });

  final int hour;
  final Animation<double> entrance;
  final Animation<double> ambient;
  final ScrollController scroll;

  /// Tanah di bawah taman, yang sebagian tertutup kartu salat.
  static const _ground = 62.0;

  @override
  Widget build(BuildContext context) {
    final phase = SkyPhase.at(hour);
    final top = MediaQuery.paddingOf(context).top + 34;

    return ClipRRect(
      borderRadius: const BorderRadius.vertical(bottom: Radius.circular(32)),
      child: Stack(
        fit: StackFit.expand,
        children: [
          SkyScene(phase: phase, ambient: ambient),
          Positioned.fill(
            top: top,
            child: AnimatedBuilder(
              animation: Listenable.merge([entrance, scroll]),
              builder: (_, child) {
                final rise = Curves.easeOutCubic.transform(entrance.value);
                final offset = scroll.hasClients ? scroll.offset : 0.0;
                return Transform.translate(
                  offset: Offset(
                    0,
                    46 * (1 - rise) + 0.22 * offset.clamp(0, 400),
                  ),
                  child: child,
                );
              },
              child: const Column(
                children: [
                  Expanded(child: MosqueScene(alignment: 0.78, scale: 0.94)),
                  SizedBox(
                    height: _ground,
                    width: double.infinity,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [MosqueScene.gardenFront, Color(0xFF1C5746)],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (phase == SkyPhase.night)
            const ColoredBox(color: Color(0x4D0B2F2B)),
          // Menjaga teks putih di kiri tetap terbaca di atas gambar.
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  AppColors.forestGreen,
                  AppColors.forestGreen.withValues(alpha: 0.9),
                  AppColors.forestGreen.withValues(alpha: 0),
                ],
                stops: const [0, 0.36, 0.66],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
