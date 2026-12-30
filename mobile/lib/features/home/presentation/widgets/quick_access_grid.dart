import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_icons.dart';
import '../../../prayer/presentation/screens/prayer_schedule_screen.dart';
import '../../../quran/presentation/providers/bookmark_provider.dart';
import '../../../quran/presentation/providers/last_read_provider.dart';
import '../../../quran/presentation/screens/bookmark_list_screen.dart';
import '../../../quran/presentation/screens/quran_reader_screen.dart';
import '../../../shell/main_tab.dart';
import '../../../tafsir/presentation/tafsir_kitab_screen.dart';

class QuickAccessGrid extends ConsumerWidget {
  const QuickAccessGrid({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    void push(Widget screen) =>
        Navigator.push(context, MaterialPageRoute(builder: (_) => screen));

    final bookmarks = ref.watch(bookmarksProvider).value?.items.length ?? 0;

    final tiles = [
      _QuickAccessTile(
        icon: AppIcons.bookOpen,
        label: 'Daftar Surah',
        onTap: () => ref.read(mainTabProvider.notifier).open(MainTab.quran),
      ),
      _QuickAccessTile(
        icon: AppIcons.bookOpenText,
        label: 'Buka Mushaf',
        onTap: () => push(
          QuranReaderScreen(
            initialPage: ref.read(lastReadProvider).value?.pageNumber ?? 1,
          ),
        ),
      ),
      _QuickAccessTile(
        icon: AppIcons.bookBookmark,
        label: 'Tafsir',
        onTap: () => push(const TafsirKitabScreen()),
      ),
      _QuickAccessTile(
        icon: AppIcons.clock,
        label: 'Jadwal Salat',
        onTap: () => push(const PrayerScheduleScreen()),
      ),
      _QuickAccessTile(
        icon: AppIcons.bookmarkSimple,
        label: 'Ayat Tersimpan',
        count: bookmarks,
        onTap: () => push(const BookmarkListScreen()),
      ),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        // Di layar sempit atau dengan huruf besar, label tidak muat jika
        // semuanya sebaris.
        final minWidth = MediaQuery.textScalerOf(context).scale(12) * 5.6;
        final perRow = [tiles.length, 3, 2].firstWhere(
          (count) => constraints.maxWidth / count >= minWidth,
          orElse: () => 2,
        );

        return Wrap(
          alignment: WrapAlignment.center,
          runSpacing: 8,
          children: [
            for (final tile in tiles)
              SizedBox(
                width: (constraints.maxWidth / perRow).floorToDouble(),
                child: tile,
              ),
          ],
        );
      },
    );
  }
}

class _QuickAccessTile extends StatelessWidget {
  const _QuickAccessTile({
    required this.icon,
    required this.label,
    required this.onTap,
    this.count = 0,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final int count;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Padding(
        padding: const EdgeInsets.all(4),
        child: Column(
          children: [
            Badge.count(
              count: count,
              isLabelVisible: count > 0,
              backgroundColor: AppColors.warning,
              child: Card(
                child: SizedBox.square(
                  dimension: 56,
                  child: Icon(icon, color: AppColors.forestGreen, size: 28),
                ),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              label,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w500,
                color: AppColors.textPrimary,
                height: 1.3,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
