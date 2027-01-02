import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/network/api_exception.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_icons.dart';
import '../../../../core/theme/app_radius.dart';
import '../../../../core/widgets/number_badge.dart';
import '../../../tafsir/presentation/tafsir_verse_screen.dart';
import '../../data/models/quran_ayah.dart';
import '../../data/models/surah.dart';
import '../../data/models/translation_view.dart';
import '../providers/quran_audio_provider.dart';
import '../providers/quran_provider.dart';
import '../providers/translation_provider.dart';
import '../widgets/ayah_with_translation.dart';
import '../widgets/bookmark_button.dart';
import '../widgets/mushaf_ornaments.dart';
import '../widgets/quran_audio_bar.dart';
import '../widgets/quran_message.dart';
import '../widgets/recitation_download_button.dart';
import '../widgets/surah_heading.dart';
import '../widgets/word_by_word_ayah.dart';
import 'quran_reader_screen.dart';

class SurahDetailScreen extends ConsumerStatefulWidget {
  const SurahDetailScreen({super.key, required this.surah});

  final Surah surah;

  @override
  ConsumerState<SurahDetailScreen> createState() => _SurahDetailScreenState();
}

class _SurahDetailScreenState extends ConsumerState<SurahDetailScreen> {
  /// Berganti saat murottal yang diikuti lanjut ke surah berikutnya.
  late Surah surah = widget.surah;

  @override
  Widget build(BuildContext context) {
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
                    // Surah berikutnya dimulai dari atas.
                    key: ValueKey(surah.number),
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
                    itemCount: surah.numberOfAyahs + 1,
                    separatorBuilder: (_, index) =>
                        SizedBox(height: index == 0 ? 16 : 12),
                    itemBuilder: (context, index) => index == 0
                        ? _SurahIntro(surah: surah)
                        : _AyahItem(
                            surah: surah,
                            ayahNumber: index,
                            onContinued: (next) => setState(() => surah = next),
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
    return Column(
      children: [
        SurahHeading(surah: surah),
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
      ],
    );
  }
}

class _AyahItem extends ConsumerStatefulWidget {
  const _AyahItem({
    required this.surah,
    required this.ayahNumber,
    required this.onContinued,
    required this.onOpenMushaf,
  });

  final Surah surah;
  final int ayahNumber;

  /// Dipanggil saat murottal lanjut dari ayat terakhir ke surah berikutnya.
  final ValueChanged<Surah> onContinued;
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
    // Sama seperti gulir di atas: yang sedang membaca bagian lain dibiarkan.
    if (ayahNumber == widget.surah.numberOfAyahs) {
      ref.listen(quranAudioProvider, (previous, next) {
        if (previous?.verseKey == '$surahNumber:$ayahNumber' &&
            next?.surah.number == surahNumber + 1) {
          widget.onContinued(next!.surah);
        }
      });
    }

    final isPlaying = ref.watch(isCurrent);

    return AnimatedContainer(
      duration: const Duration(milliseconds: 250),
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: isPlaying ? AppColors.cream : MushafColors.paper,
        borderRadius: BorderRadius.circular(AppRadius.lg),
      ),
      // Digambar di atas isi, supaya garisnya tidak tertutup kepala kartu.
      foregroundDecoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(color: MushafColors.cardBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ColoredBox(
            color: AppColors.sage.withValues(alpha: 0.16),
            // Supaya riak sentuhan tombol tidak tertutup latar kartu.
            child: Material(
              type: MaterialType.transparency,
              child: Padding(
                padding: const EdgeInsets.only(left: 12, right: 4),
                child: Row(
                  children: [
                    Semantics(
                      label: 'Ayat $ayahNumber',
                      excludeSemantics: true,
                      child: NumberBadge(ayahNumber, color: MushafColors.gold),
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
                      icon: const Icon(AppIcons.tafsir, size: 20),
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
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: ayah.when(
                // Tinggi tetap, supaya gulir cepat tidak meminta banyak bagian.
                loading: () => const [SizedBox(height: 120)],
                error: (_, _) => [
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton.icon(
                      onPressed: () => ref.invalidate(
                        surahChunkProvider((
                          surahNumber,
                          ayahChunk(ayahNumber),
                        )),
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
            ),
          ),
        ],
      ),
    );
  }
}
