import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/network/api_exception.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_icons.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/number_badge.dart';
import '../../../../core/widgets/ornament_frame.dart';
import '../../../tafsir/presentation/tafsir_verse_screen.dart';
import '../../data/models/quran_ayah.dart';
import '../../data/models/surah.dart';
import '../../data/models/translation_view.dart';
import '../providers/quran_audio_provider.dart';
import '../providers/quran_provider.dart';
import '../providers/translation_provider.dart';
import '../widgets/ayah_with_translation.dart';
import '../widgets/bookmark_button.dart';
import '../widgets/mushaf_page_view.dart';
import '../widgets/quran_audio_bar.dart';
import '../widgets/quran_message.dart';
import '../widgets/recitation_download_button.dart';
import '../widgets/translation_credit.dart';
import '../widgets/word_by_word_ayah.dart';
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
      bottomNavigationBar: const QuranAudioBar(),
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
                            surah: surah,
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
        const SizedBox(height: 16),
        Consumer(
          builder: (context, ref, _) => Wrap(
            alignment: WrapAlignment.center,
            spacing: 10,
            children: [
              FilledButton.icon(
                onPressed: () =>
                    ref.read(quranAudioProvider.notifier).playFrom(surah, 1),
                icon: const Icon(AppIcons.playFill, size: 18),
                label: const Text('Putar surah'),
              ),
              RecitationDownloadButton(surah: surah),
            ],
          ),
        ),
        const SizedBox(height: 12),
        const TranslationCredit(),
        Consumer(
          builder: (context, ref, _) =>
              ref.watch(translationViewProvider).value ==
                  TranslationView.perWord
              ? Text(
                  'Arti per kata: Quran Foundation, penerjemah tidak disebutkan',
                  textAlign: TextAlign.center,
                  style: text.bodySmall,
                )
              : const SizedBox.shrink(),
        ),
      ],
    );
  }
}

class _AyahItem extends ConsumerStatefulWidget {
  const _AyahItem({
    required this.surah,
    required this.ayahNumber,
    required this.onOpenMushaf,
  });

  final Surah surah;
  final int ayahNumber;
  final ValueChanged<QuranAyah> onOpenMushaf;

  @override
  ConsumerState<_AyahItem> createState() => _AyahItemState();
}

class _AyahItemState extends ConsumerState<_AyahItem> {
  /// Daftar mengikuti bacaan selama ayatnya masih di sekitar layar. Ayat yang
  /// jauh belum dibangun, jadi pengguna yang menggulir pergi tidak ditarik
  /// kembali.
  void _scrollHere() {
    Scrollable.ensureVisible(
      context,
      alignment: 0.1,
      duration: const Duration(milliseconds: 400),
      curve: Curves.easeInOut,
    );
  }

  @override
  Widget build(BuildContext context) {
    final surahNumber = widget.surah.number;
    final ayahNumber = widget.ayahNumber;
    final text = Theme.of(context).textTheme;
    final ayah = ref.watch(ayahProvider((surahNumber, ayahNumber)));
    final isCurrent = quranAudioProvider.select(
      (audio) => audio?.verseKey == '$surahNumber:$ayahNumber',
    );
    ref.listen(isCurrent, (_, current) {
      if (current) _scrollHere();
    });

    return Container(
      padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 8),
      decoration: BoxDecoration(
        color: ref.watch(isCurrent) ? AppColors.cream : null,
        borderRadius: BorderRadius.circular(12),
      ),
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
              IconButton(
                tooltip: 'Putar dari ayat $ayahNumber',
                icon: const Icon(AppIcons.play, size: 20),
                onPressed: () => ref
                    .read(quranAudioProvider.notifier)
                    .playFrom(widget.surah, ayahNumber),
              ),
              IconButton(
                tooltip: 'Tafsir ayat $ayahNumber',
                icon: const Icon(AppIcons.bookBookmark, size: 20),
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => TafsirVerseScreen(
                      surah: widget.surah,
                      ayahNumber: ayahNumber,
                    ),
                  ),
                ),
              ),
              if (ayah.value case final value?) ...[
                BookmarkButton(
                  surahNumber: surahNumber,
                  ayahNumber: ayahNumber,
                  pageNumber: value.pageNumber,
                ),
                IconButton(
                  tooltip: 'Buka ayat $ayahNumber di mushaf',
                  icon: const Icon(AppIcons.bookOpenText, size: 20),
                  onPressed: () => widget.onOpenMushaf(value),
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
                : ref.watch(translationViewProvider).value ==
                      TranslationView.perWord
                ? [WordByWordAyah(ayah: value)]
                : [AyahWithTranslation(ayah: value)],
          ),
        ],
      ),
    );
  }
}
