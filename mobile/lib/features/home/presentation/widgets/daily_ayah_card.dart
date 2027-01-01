import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_icons.dart';
import '../../../../core/theme/app_radius.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/loaded_fade.dart';
import '../../../../core/widgets/mosque_scene.dart';
import '../../../../core/widgets/pressable_card.dart';
import '../../../quran/data/models/quran_ayah.dart';
import '../../../quran/presentation/providers/quran_provider.dart';
import '../../../quran/presentation/screens/quran_reader_screen.dart';
import '../../../quran/presentation/widgets/bookmark_button.dart';
import '../../../quran/presentation/widgets/mushaf_page_view.dart';
import '../providers/daily_ayah_provider.dart';
import '../../../quran/presentation/widgets/translation_remark.dart';

class DailyAyahCard extends ConsumerWidget {
  const DailyAyahCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final content = ref
        .watch(dailyAyahProvider)
        .when(
          loading: () => const Card(
            child: SizedBox(
              height: 170,
              child: Center(child: CircularProgressIndicator()),
            ),
          ),
          error: (_, _) => const _Unavailable(),
          data: (ayah) =>
              ayah == null ? const _Unavailable() : _AyahContent(ayah),
        );

    return LoadedFade(child: content);
  }
}

class _Unavailable extends ConsumerWidget {
  const _Unavailable();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Card(
      child: ListTile(
        title: const Text('Ayat Hari Ini belum dapat dimuat.'),
        trailing: IconButton(
          tooltip: 'Muat ulang Ayat Hari Ini',
          onPressed: () => ref.invalidate(dailyAyahProvider),
          icon: const Icon(AppIcons.arrowClockwise),
        ),
      ),
    );
  }
}

class _AyahContent extends ConsumerWidget {
  const _AyahContent(this.ayah);

  final QuranAyah ayah;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final text = Theme.of(context).textTheme;
    final surah = ref
        .watch(surahListProvider)
        .value
        ?.where((surah) => surah.number == ayah.surahNumber)
        .firstOrNull;

    return PressableCard(
      gradient: const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Color(0xFFFFFDF7), Color(0xFFFAF1DC)],
      ),
      onTap: () => Navigator.push(
        context,
        MaterialPageRoute(
          // Melihat ayat hari ini tidak mengubah "terakhir dibaca".
          builder: (_) => QuranReaderScreen.lookup(
            initialPage: ayah.pageNumber,
            verse: (ayah.surahNumber, ayah.ayahNumber),
          ),
        ),
      ),
      child: Stack(
        children: [
          const Positioned(
            right: 0,
            bottom: 0,
            width: 190,
            height: 96,
            child: _FadedMosque(),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 6, 6, 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 7,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.success,
                        borderRadius: BorderRadius.circular(AppRadius.sm),
                      ),
                      child: const Icon(
                        AppIcons.quotesFill,
                        size: 14,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text('Ayat Hari Ini', style: text.titleMedium),
                    ),
                    BookmarkButton(
                      surahNumber: ayah.surahNumber,
                      ayahNumber: ayah.ayahNumber,
                      pageNumber: ayah.pageNumber,
                    ),
                  ],
                ),
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const SizedBox(height: 4),
                      Text(
                        ayah.text,
                        textAlign: TextAlign.center,
                        textDirection: TextDirection.rtl,
                        style: const TextStyle(
                          fontFamily: MushafFont.uthmani,
                          fontFamilyFallback: [AppTypography.arabicFont],
                          fontSize: 23,
                          height: 1.9,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(ayah.translation, style: text.bodyMedium),
                      TranslationRemark(ayah.remark),
                    ],
                  ),
                ),
                const SizedBox(height: 34),
                Align(
                  alignment: Alignment.centerLeft,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFDCEBDC),
                      borderRadius: BorderRadius.circular(AppRadius.pill),
                    ),
                    child: Text(
                      '${surah?.nameLatin ?? 'Surah ${ayah.surahNumber}'} • '
                      'Ayat ${ayah.ayahNumber}',
                      style: text.bodySmall?.copyWith(
                        fontWeight: FontWeight.w600,
                        color: AppColors.forestGreen,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Masjid di sudut kartu yang memudar ke arah teks.
class _FadedMosque extends StatelessWidget {
  const _FadedMosque();

  @override
  Widget build(BuildContext context) => ShaderMask(
    blendMode: BlendMode.dstIn,
    shaderCallback: (rect) => const LinearGradient(
      colors: [Colors.transparent, Colors.black],
      stops: [0, 0.5],
    ).createShader(rect),
    child: const MosqueScene(alignment: 0.68, scale: 0.92),
  );
}
