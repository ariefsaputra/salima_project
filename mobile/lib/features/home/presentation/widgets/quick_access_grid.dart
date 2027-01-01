import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_icons.dart';
import '../../../../core/theme/app_radius.dart';
import '../../../../core/widgets/duotone_icon.dart';
import '../../../../core/widgets/entrance.dart';
import '../../../../core/widgets/menu_card.dart';
import '../../../../core/widgets/pressable_card.dart';
import '../../../about/about_screen.dart';
import '../../../dzikir/presentation/dzikir_screen.dart';
import '../../../dzikir/presentation/tasbih_screen.dart';
import '../../../hijri/hijri_calendar_screen.dart';
import '../../../prayer/presentation/screens/prayer_schedule_screen.dart';
import '../../../progress/presentation/progress_screen.dart';
import '../../../qibla/qibla_screen.dart';
import '../../../quran/presentation/providers/bookmark_provider.dart';
import '../../../quran/presentation/providers/last_read_provider.dart';
import '../../../quran/presentation/screens/bookmark_list_screen.dart';
import '../../../quran/presentation/screens/quran_reader_screen.dart';
import '../../../quran/presentation/screens/verse_search_screen.dart';
import '../../../shell/main_tab.dart';
import '../../../tafsir/presentation/tafsir_kitab_screen.dart';
import '../../../tafsir/presentation/widgets/book_art.dart';

/// Menu cepat. Menu yang fiturnya belum ada tampil redup.
class QuickAccessGrid extends ConsumerWidget {
  const QuickAccessGrid({super.key, required this.entrance});

  final Animation<double> entrance;

  static const _gap = 8.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    void push(Widget screen) =>
        Navigator.push(context, MaterialPageRoute(builder: (_) => screen));

    final bookmarks = ref.watch(bookmarksProvider).value?.items.length ?? 0;

    final tiles = [
      _QuickAccessTile(
        icon: AppIcons.quran,
        label: 'Al-Qur\'an',
        onTap: () => ref.read(mainTabProvider.notifier).open(MainTab.quran),
      ),
      _QuickAccessTile.highlighted(
        art: const BookStack(variant: 1, size: 36),
        label: 'Tafsir',
        onTap: () => push(const TafsirKitabScreen()),
      ),
      _QuickAccessTile(
        icon: AppIcons.clock,
        label: 'Jadwal Salat',
        onTap: () => push(const PrayerScheduleScreen()),
      ),
      _QuickAccessTile(
        icon: AppIcons.kaaba,
        label: 'Kiblat',
        onTap: () => push(const QiblaScreen()),
      ),
      _QuickAccessTile(
        icon: AppIcons.handsPraying,
        label: 'Dzikir & Doa',
        onTap: () => push(const DzikirScreen()),
      ),
      _QuickAccessTile(
        icon: AppIcons.calendarDots,
        label: 'Kalender Hijriah',
        onTap: () => push(const HijriCalendarScreen()),
      ),
      const _QuickAccessTile(
        icon: AppIcons.graduationCap,
        label: 'Ilmu & Artikel',
      ),
      _QuickAccessTile(
        icon: AppIcons.bookmarkSimple,
        label: 'Bookmark',
        count: bookmarks,
        onTap: () => push(const BookmarkListScreen()),
      ),
      _QuickAccessTile(
        icon: AppIcons.chartBar,
        label: 'Progress Mengaji',
        onTap: () => push(const ProgressScreen()),
      ),
      _QuickAccessTile(
        icon: AppIcons.squaresFour,
        label: 'Lainnya',
        onTap: () => _showMore(context, ref),
      ),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        // Di layar sempit atau dengan huruf besar, label tidak muat jika
        // terlalu banyak menu sebaris.
        final scaler = MediaQuery.textScalerOf(context);
        final perRow = [5, 4, 3, 2].firstWhere(
          (count) => constraints.maxWidth / count - _gap >= scaler.scale(56),
          orElse: () => 2,
        );
        final width = ((constraints.maxWidth - _gap * (perRow - 1)) / perRow)
            .floorToDouble();

        return Wrap(
          alignment: WrapAlignment.center,
          spacing: _gap,
          runSpacing: _gap,
          children: [
            for (final (index, tile) in tiles.indexed)
              SizedBox(
                width: width,
                // Ikon, dua baris label, dan jaraknya.
                height: 56 + scaler.scale(11) * 1.25 * 2,
                child: Entrance(
                  animation: entrance,
                  start: 0.2 + 0.03 * index,
                  child: tile,
                ),
              ),
          ],
        );
      },
    );
  }

  void _showMore(BuildContext context, WidgetRef ref) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (sheet) {
        void open(Widget screen) {
          Navigator.pop(sheet);
          Navigator.push(context, MaterialPageRoute(builder: (_) => screen));
        }

        return SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: Column(
              children: [
                MenuCard(
                  icon: AppIcons.bookOpenText,
                  title: 'Buka Mushaf',
                  subtitle: 'Lanjut di halaman yang terakhir dibaca',
                  onTap: () => open(
                    QuranReaderScreen(
                      initialPage:
                          ref.read(lastReadProvider).value?.pageNumber ?? 1,
                    ),
                  ),
                ),
                MenuCard(
                  icon: AppIcons.magnifyingGlass,
                  title: 'Cari Ayat',
                  subtitle: 'Dari teks Arab atau terjemahan',
                  onTap: () => open(const VerseSearchScreen()),
                ),
                MenuCard(
                  icon: AppIcons.tasbih,
                  title: 'Tasbih',
                  subtitle: 'Penghitung dzikir',
                  onTap: () => open(const TasbihScreen()),
                ),
                MenuCard(
                  icon: AppIcons.info,
                  title: 'Tentang Aplikasi',
                  subtitle: 'Sumber dan lisensi',
                  onTap: () => open(const AboutScreen()),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _QuickAccessTile extends StatelessWidget {
  const _QuickAccessTile({
    required IconData this.icon,
    required this.label,
    this.onTap,
    this.count = 0,
  }) : art = null;

  const _QuickAccessTile.highlighted({
    required Widget this.art,
    required this.label,
    required this.onTap,
  }) : icon = null,
       count = 0;

  final IconData? icon;

  /// Gambar pengganti ikon pada menu sorotan yang berlatar hijau.
  final Widget? art;
  final String label;

  /// Null jika fiturnya belum tersedia.
  final VoidCallback? onTap;
  final int count;

  @override
  Widget build(BuildContext context) {
    final available = onTap != null;
    const muted = AppColors.textSecondary;

    return Semantics(
      hint: available ? null : 'Belum tersedia',
      child: PressableCard(
        pressedScale: 0.92,
        color: available ? null : const Color(0xFFF1EFE7),
        gradient: art == null
            ? null
            : const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color(0xFF2B7A62), AppColors.forestGreen],
              ),
        onTap:
            onTap ??
            () => ScaffoldMessenger.of(context)
              ..hideCurrentSnackBar()
              ..showSnackBar(
                SnackBar(
                  behavior: SnackBarBehavior.floating,
                  content: Text('$label belum tersedia.'),
                ),
              ),
        child: Stack(
          children: [
            Padding(
              // Menu redup memberi tempat bagi tanda "Segera" di atas ikon.
              padding: EdgeInsets.fromLTRB(2, available ? 9 : 16, 2, 5),
              child: Column(
                children: [
                  SizedBox(
                    height: available ? 36 : 29,
                    child:
                        art ??
                        (available
                            ? DuotoneIcon(icon!, size: 30)
                            : Icon(icon, size: 25, color: muted)),
                  ),
                  Expanded(
                    child: Center(
                      child: Text(
                        label,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w500,
                          height: 1.25,
                          color: art != null
                              ? Colors.white
                              : available
                              ? AppColors.textPrimary
                              : muted,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            if (count > 0)
              Positioned(
                top: 5,
                right: 5,
                child: Badge.count(
                  count: count,
                  backgroundColor: AppColors.warning,
                ),
              ),
            if (!available)
              const Positioned(
                top: 0,
                right: 0,
                child: ExcludeSemantics(child: _SoonTag()),
              ),
          ],
        ),
      ),
    );
  }
}

class _SoonTag extends StatelessWidget {
  const _SoonTag();

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.fromLTRB(7, 2, 7, 3),
    decoration: const BoxDecoration(
      color: AppColors.cream,
      borderRadius: BorderRadius.only(
        bottomLeft: Radius.circular(AppRadius.sm),
      ),
    ),
    child: const Text(
      'Segera',
      textScaler: TextScaler.noScaling,
      style: TextStyle(
        fontSize: 8.5,
        fontWeight: FontWeight.w600,
        color: Color(0xFF7A5A16),
      ),
    ),
  );
}
