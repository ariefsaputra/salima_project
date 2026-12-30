import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/date_labels.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_icons.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/mosque_scene.dart';
import '../../../prayer/presentation/providers/hijri_date_provider.dart';
import 'sky_scene.dart';

class HomeHeader extends ConsumerWidget {
  const HomeHeader({super.key, required this.now});

  final DateTime now;

  static (String, IconData) _greeting(int hour) => switch (hour) {
    >= 3 && < 11 => ('Selamat pagi', AppIcons.sunHorizonFill),
    >= 11 && < 15 => ('Selamat siang', AppIcons.sunFill),
    >= 15 && < 18 => ('Selamat sore', AppIcons.cloudSunFill),
    _ => ('Selamat malam', AppIcons.moonStarsFill),
  };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final hijri = ref.watch(hijriDateProvider).value;
    final (greeting, icon) = _greeting(now.hour);
    const small = TextStyle(color: Colors.white, fontSize: 12, height: 1.4);
    const strong = TextStyle(
      fontFamily: AppTypography.headingFont,
      fontWeight: FontWeight.w700,
      color: Colors.white,
    );

    return SafeArea(
      bottom: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 42,
                  height: 42,
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(
                    color: AppColors.warmIvory,
                    borderRadius: BorderRadius.circular(13),
                  ),
                  child: Image.asset(
                    'assets/images/salima_symbol.png',
                    excludeFromSemantics: true,
                    cacheHeight: 120,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Salima',
                        style: strong.copyWith(fontSize: 22, height: 1.15),
                      ),
                      const Text('Muslim Super App', style: small),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            _IconLine(
              leading: CircleAvatar(
                radius: 17,
                backgroundColor: Colors.white.withValues(alpha: 0.16),
                child: Icon(icon, size: 19, color: AppColors.softGold),
              ),
              children: [
                Text(greeting, style: small),
                Text('Assalamu\'alaikum', style: strong.copyWith(fontSize: 18)),
              ],
            ),
            const SizedBox(height: 10),
            _IconLine(
              leading: const Icon(
                AppIcons.calendarDots,
                size: 20,
                color: Colors.white,
              ),
              children: [
                Text(
                  '${dayName(now)}, ${hijri ?? dateLabel(now)}',
                  style: small.copyWith(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                // Tinggi header tetap saat tanggal hijriah belum ada.
                Text(hijri == null ? '' : dateLabel(now), style: small),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _IconLine extends StatelessWidget {
  const _IconLine({required this.leading, required this.children});

  final Widget leading;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      SizedBox(width: 34, child: Center(child: leading)),
      const SizedBox(width: 10),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: children,
        ),
      ),
    ],
  );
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
    final top = MediaQuery.paddingOf(context).top + 50;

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
