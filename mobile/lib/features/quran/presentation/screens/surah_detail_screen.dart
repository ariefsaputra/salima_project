import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/network/api_exception.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_icons.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/number_badge.dart';
import '../../../../core/widgets/ornament_frame.dart';
import '../../data/models/quran_ayah.dart';
import '../../data/models/surah.dart';
import '../providers/quran_provider.dart';
import '../widgets/bookmark_button.dart';
import '../widgets/mushaf_page_view.dart';
import '../widgets/quran_message.dart';
import 'quran_reader_screen.dart';

class SurahDetailScreen extends ConsumerWidget {
  const SurahDetailScreen({super.key, required this.surah});

  final Surah surah;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final firstChunk = surahChunkProvider((surah.number, 1));

    void openMushaf({required int page, required int ayah}) {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) =>
              QuranReaderScreen(initialPage: page, start: (surah.number, ayah)),
        ),
      );
    }

    QuranMessage message(String title, String text) => QuranMessage(
      icon: AppIcons.cloudSlash,
      title: title,
      message: text,
      onRetry: () => ref.invalidate(firstChunk),
    );

    return Scaffold(
      appBar: AppBar(
        centerTitle: true,
        title: Text(surah.nameLatin),
        actions: [
          IconButton(
            tooltip: 'Buka di mushaf',
            icon: const Icon(AppIcons.bookOpenText),
            onPressed: () => openMushaf(page: surah.startPage, ayah: 1),
          ),
        ],
      ),
      body: ref
          .watch(firstChunk)
          .when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (error, _) => message(
              'Surah belum dapat dimuat',
              error is ApiException
                  ? error.message
                  : 'Terjadi kesalahan saat menyiapkan surah.',
            ),
            data: (ayahs) => ayahs.isEmpty
                ? message(
                    'Surah belum tersedia',
                    'Teks surah ini belum ada di server Salima.',
                  )
                : ListView.separated(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
                    itemCount: surah.numberOfAyahs + 1,
                    separatorBuilder: (_, index) => index == 0
                        ? const SizedBox(height: 8)
                        : const Divider(height: 1),
                    itemBuilder: (context, index) => index == 0
                        ? _SurahIntro(surah: surah)
                        : _AyahItem(
                            surahNumber: surah.number,
                            ayahNumber: index,
                            onOpenMushaf: (ayah) => openMushaf(
                              page: ayah.pageNumber,
                              ayah: ayah.ayahNumber,
                            ),
                          ),
                  ),
          ),
    );
  }
}

class _SurahIntro extends StatelessWidget {
  const _SurahIntro({required this.surah});

  final Surah surah;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;

    return Column(
      children: [
        OrnamentFrame(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(28, 16, 28, 18),
            child: Column(
              children: [
                Text(
                  surah.nameArabic,
                  textDirection: TextDirection.rtl,
                  style: const TextStyle(
                    fontFamily: AppTypography.arabicFont,
                    fontSize: 30,
                    color: AppColors.forestGreen,
                  ),
                ),
                if (surah.translation.isNotEmpty)
                  Text(surah.translation, style: text.titleMedium),
                const SizedBox(height: 4),
                SizedBox(
                  width: double.infinity,
                  child: Text(
                    [
                      if (surah.revelation.isNotEmpty) surah.revelation,
                      '${surah.numberOfAyahs} Ayat',
                    ].join(' · '),
                    textAlign: TextAlign.center,
                    style: text.bodyMedium,
                  ),
                ),
              ],
            ),
          ),
        ),
        // Basmalah Al-Fatihah adalah ayat 1, dan At-Taubah tanpa basmalah.
        if (surah.number != 1 && surah.number != 9) ...[
          const SizedBox(height: 20),
          const Text(
            MushafPageView.basmalah,
            textDirection: TextDirection.rtl,
            style: TextStyle(
              fontFamily: MushafFont.uthmani,
              fontSize: 26,
              color: AppColors.textPrimary,
            ),
          ),
        ],
        const SizedBox(height: 12),
        Text('Terjemahan: Kementerian Agama RI', style: text.bodySmall),
      ],
    );
  }
}

class _AyahItem extends ConsumerWidget {
  const _AyahItem({
    required this.surahNumber,
    required this.ayahNumber,
    required this.onOpenMushaf,
  });

  final int surahNumber;
  final int ayahNumber;
  final ValueChanged<QuranAyah> onOpenMushaf;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final text = Theme.of(context).textTheme;
    final ayah = ref.watch(ayahProvider((surahNumber, ayahNumber)));

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Semantics(
                label: 'Ayat $ayahNumber',
                excludeSemantics: true,
                child: NumberBadge(ayahNumber, color: AppColors.softGold),
              ),
              const Spacer(),
              if (ayah.value case final value?) ...[
                BookmarkButton(
                  surahNumber: surahNumber,
                  ayahNumber: ayahNumber,
                  pageNumber: value.pageNumber,
                ),
                IconButton(
                  tooltip: 'Buka ayat $ayahNumber di mushaf',
                  icon: const Icon(AppIcons.bookOpenText, size: 20),
                  onPressed: () => onOpenMushaf(value),
                ),
              ],
            ],
          ),
          ...ayah.when(
            // Tinggi tetap, supaya gulir cepat tidak meminta banyak bagian.
            loading: () => const [SizedBox(height: 120)],
            error: (_, _) => [
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  onPressed: () => ref.invalidate(
                    surahChunkProvider((surahNumber, ayahChunk(ayahNumber))),
                  ),
                  icon: const Icon(AppIcons.arrowClockwise),
                  label: const Text('Ayat gagal dimuat. Coba lagi'),
                ),
              ),
            ],
            data: (value) => value == null
                ? [Text('Ayat ini belum tersedia.', style: text.bodySmall)]
                : [
                    Text(
                      value.text,
                      textDirection: TextDirection.rtl,
                      style: const TextStyle(
                        fontFamily: MushafFont.uthmani,
                        fontSize: 26,
                        height: 2,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    if (value.translation.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      Text(value.translation, style: text.bodyMedium),
                    ],
                  ],
          ),
        ],
      ),
    );
  }
}
