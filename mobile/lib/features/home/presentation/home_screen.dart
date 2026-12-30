import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/entrance.dart';
import '../../prayer/presentation/widgets/prayer_location_notice.dart';
import '../../shell/main_tab.dart';
import 'widgets/daily_ayah_card.dart';
import 'widgets/home_header.dart';
import 'widgets/last_read_card.dart';
import 'widgets/prayer_time_section.dart';
import 'widgets/quick_access_grid.dart';

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen>
    with TickerProviderStateMixin {
  /// Bagian kartu salat yang menindih header.
  static const _overlap = 56.0;

  final _scroll = ScrollController();

  /// Bagian-bagian layar masuk berurutan, sekali saat Beranda dibuka.
  late final _entrance = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  );

  /// Gerakan awan, bintang, dan lentera. Sengaja berhenti sendiri: animasi
  /// tanpa akhir membuat HP menggambar layar terus-menerus dan boros baterai.
  late final _ambient = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 14),
  );

  late final AppLifecycleListener _lifecycle;
  bool _started = false;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(onShow: _replay);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Pengaturan "hapus animasi" di HP: langsung tampil di keadaan akhir.
    if (MediaQuery.disableAnimationsOf(context)) {
      _entrance.value = 1;
      _ambient.value = 1;
    } else if (!_started) {
      _entrance.forward();
      _ambient.forward();
    }
    _started = true;
  }

  /// Dipanggil saat pengguna kembali ke Beranda. Salam dan langitnya ikut
  /// disesuaikan dengan jam sekarang.
  void _replay() {
    if (!mounted) return;
    setState(() {});
    if (!MediaQuery.disableAnimationsOf(context)) _ambient.forward(from: 0);
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    _scroll.dispose();
    _entrance.dispose();
    _ambient.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(mainTabProvider, (_, tab) {
      if (tab == MainTab.home) _replay();
    });
    final now = DateTime.now();
    const side = EdgeInsets.symmetric(horizontal: 16);

    return AnnotatedRegion<SystemUiOverlayStyle>(
      // Header hijau sampai ke balik status bar.
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        body: Stack(
          children: [
            SingleChildScrollView(
              controller: _scroll,
              padding: const EdgeInsets.only(bottom: 24),
              child: Column(
                children: [
                  Stack(
                    children: [
                      Positioned.fill(
                        bottom: _overlap,
                        child: HomeHeaderBackground(
                          hour: now.hour,
                          entrance: _entrance,
                          ambient: _ambient,
                          scroll: _scroll,
                        ),
                      ),
                      Column(
                        children: [
                          Entrance(
                            animation: _entrance,
                            start: 0,
                            rise: 16,
                            child: HomeHeader(now: now),
                          ),
                          Padding(
                            padding: side,
                            child: Entrance(
                              animation: _entrance,
                              start: 0.12,
                              child: PrayerTimeSection(ambient: _ambient),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                  const Padding(padding: side, child: PrayerLocationNotice()),
                  const SizedBox(height: 18),
                  Padding(
                    padding: side,
                    child: QuickAccessGrid(entrance: _entrance),
                  ),
                  const SizedBox(height: 18),
                  Padding(
                    padding: side,
                    child: Entrance(
                      animation: _entrance,
                      start: 0.45,
                      child: const LastReadCard(),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Padding(
                    padding: side,
                    child: Entrance(
                      animation: _entrance,
                      start: 0.55,
                      child: const DailyAyahCard(),
                    ),
                  ),
                ],
              ),
            ),
            _StatusBarShade(scroll: _scroll),
          ],
        ),
      ),
    );
  }
}

/// Menjaga ikon putih di status bar tetap terbaca setelah header tergulir.
class _StatusBarShade extends StatelessWidget {
  const _StatusBarShade({required this.scroll});

  final ScrollController scroll;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: scroll,
      builder: (context, _) => Container(
        height: MediaQuery.paddingOf(context).top,
        color: AppColors.forestGreen.withValues(
          alpha: scroll.hasClients ? (scroll.offset / 80).clamp(0, 1) : 0,
        ),
      ),
    );
  }
}
