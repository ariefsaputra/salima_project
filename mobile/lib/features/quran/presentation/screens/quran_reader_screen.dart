import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/network/api_exception.dart';
import '../../../../core/theme/app_colors.dart';
import '../../data/models/last_read.dart';
import '../../data/models/quran_page.dart';
import '../../data/models/surah.dart';
import '../providers/last_read_provider.dart';
import '../providers/quran_provider.dart';
import '../widgets/mushaf_page_view.dart';

class QuranReaderScreen extends ConsumerStatefulWidget {
  const QuranReaderScreen({super.key, required this.initialPage, this.surah});

  final int initialPage;

  /// Surah yang dipilih pengguna. Satu halaman bisa memuat beberapa surah,
  /// jadi posisi bacaan dimulai dari surah ini, bukan dari awal halaman.
  final Surah? surah;

  @override
  ConsumerState<QuranReaderScreen> createState() => _QuranReaderScreenState();
}

class _QuranReaderScreenState extends ConsumerState<QuranReaderScreen> {
  late final PageController _controller;
  late int _page;
  String? _selectedVerse;

  @override
  void initState() {
    super.initState();
    _page = widget.initialPage.clamp(1, MushafPage.totalPages);
    _controller = PageController(initialPage: _page - 1);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _onPageChanged(int index) {
    setState(() {
      _page = index + 1;
      _selectedVerse = null;
    });

    // Halaman tetangga sering sudah termuat sebelum digeser ke sana.
    final page = ref.read(mushafPageProvider(_page)).value;
    if (page != null) unawaited(_rememberPage(page));
  }

  Future<void> _rememberPage(MushafPage page) async {
    if (page.isEmpty) return;

    final lastRead = await ref.read(lastReadProvider.future);
    if (!mounted || page.number != _page) return;

    final surah = widget.surah;
    final chosen = page.number == surah?.startPage
        ? page.words.where((word) => word.surahNumber == surah!.number)
        : const <MushafWord>[];

    if (chosen.isNotEmpty) {
      if (lastRead?.pageNumber == page.number &&
          lastRead?.surahNumber == surah!.number) {
        return;
      }
      await _save(chosen.first);
    } else if (lastRead?.pageNumber != page.number) {
      // Ayat yang ditandai di halaman ini tidak ditimpa awal halamannya.
      await _save(page.words.first);
    }
  }

  Future<void> _save(MushafWord word) async {
    final surahs = await ref.read(surahListProvider.future);
    if (!mounted) return;

    await ref
        .read(lastReadProvider.notifier)
        .save(
          LastRead(
            surahNumber: word.surahNumber,
            ayahNumber: word.ayahNumber,
            surahName: _surahName(surahs, word.surahNumber),
            pageNumber: word.pageNumber,
            updatedAt: DateTime.now(),
          ),
        );
  }

  static String _surahName(List<Surah> surahs, int number) =>
      surahs.where((surah) => surah.number == number).firstOrNull?.nameLatin ??
      'Surah $number';

  Future<void> _onVerseTap(MushafWord word) async {
    setState(() => _selectedVerse = word.verseKey);

    final surahs = ref.read(surahListProvider).value ?? const [];
    final marked = await showModalBottomSheet<bool>(
      context: context,
      backgroundColor: AppColors.warmIvory,
      showDragHandle: true,
      builder: (context) => _VerseSheet(
        title:
            '${_surahName(surahs, word.surahNumber)} · Ayat ${word.ayahNumber}',
      ),
    );
    if (!mounted) return;

    setState(() => _selectedVerse = null);
    if (marked != true) return;

    await _save(word);
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Ditandai sebagai terakhir dibaca.')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final surahs = ref.watch(surahListProvider).value ?? const <Surah>[];
    final current = ref.watch(mushafPageProvider(_page)).value;

    ref.listen(mushafPageProvider(_page), (_, next) {
      final page = next.value;
      if (page != null && !next.isLoading) unawaited(_rememberPage(page));
    });

    final first = current?.words.firstOrNull;

    return Scaffold(
      backgroundColor: AppColors.warmIvory,
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              first == null
                  ? 'Al-Qur\'an'
                  : {
                      first.surahNumber,
                      current!.words.last.surahNumber,
                    }.map((number) => _surahName(surahs, number)).join(' – '),
            ),
            Text(
              [
                if (first != null) 'Juz ${first.juzNumber}',
                'Halaman $_page',
              ].join(' · '),
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ),
      ),
      body: SafeArea(
        // Mushaf dibuka dari kanan ke kiri.
        child: Directionality(
          textDirection: TextDirection.rtl,
          child: PageView.builder(
            controller: _controller,
            itemCount: MushafPage.totalPages,
            onPageChanged: _onPageChanged,
            itemBuilder: (context, index) => _ReaderPage(
              number: index + 1,
              selectedVerse: _selectedVerse,
              onVerseTap: _onVerseTap,
            ),
          ),
        ),
      ),
    );
  }
}

class _ReaderPage extends ConsumerWidget {
  const _ReaderPage({
    required this.number,
    required this.selectedVerse,
    required this.onVerseTap,
  });

  final int number;
  final String? selectedVerse;
  final ValueChanged<MushafWord> onVerseTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    void retry() {
      if (ref.read(surahListProvider).hasError) {
        ref.invalidate(surahListProvider);
      }
      ref.invalidate(mushafPageProvider(number));
    }

    return ref
        .watch(mushafPageProvider(number))
        .when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (error, _) => _ReaderMessage(
            icon: Icons.cloud_off_rounded,
            title: 'Halaman $number belum dapat dimuat',
            message: error is ApiException
                ? error.message
                : 'Terjadi kesalahan saat menyiapkan halaman.',
            onRetry: retry,
          ),
          data: (page) {
            if (page.isEmpty) {
              return _ReaderMessage(
                icon: Icons.menu_book_rounded,
                title: 'Halaman $number belum tersedia',
                message: 'Teks halaman ini belum ada di server Salima.',
                onRetry: retry,
              );
            }

            return Column(
              children: [
                if (!page.isComplete) const _IncompleteNotice(),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
                    child: MushafPageView(
                      page: page,
                      selectedVerse: selectedVerse,
                      onVerseTap: onVerseTap,
                    ),
                  ),
                ),
              ],
            );
          },
        );
  }
}

class _IncompleteNotice extends StatelessWidget {
  const _IncompleteNotice();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.symmetric(horizontal: 16),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: AppColors.softGold.withValues(alpha: 0.35),
        borderRadius: BorderRadius.circular(10),
      ),
      child: const Text(
        'Halaman ini belum lengkap. Sebagian ayat belum ada di server.',
        textDirection: TextDirection.ltr,
        style: TextStyle(fontSize: 12),
      ),
    );
  }
}

class _ReaderMessage extends StatelessWidget {
  const _ReaderMessage({
    required this.icon,
    required this.title,
    required this.message,
    required this.onRetry,
  });

  final IconData icon;
  final String title;
  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;

    return Directionality(
      textDirection: TextDirection.ltr,
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            children: [
              Icon(icon, size: 42),
              const SizedBox(height: 12),
              Text(title, style: text.titleMedium, textAlign: TextAlign.center),
              const SizedBox(height: 6),
              Text(
                message,
                style: text.bodyMedium,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 16),
              FilledButton.icon(
                onPressed: onRetry,
                icon: const Icon(Icons.refresh),
                label: const Text('Coba lagi'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _VerseSheet extends StatelessWidget {
  const _VerseSheet({required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(title, style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          ListTile(
            leading: const Icon(
              Icons.bookmark_added_outlined,
              color: AppColors.forestGreen,
            ),
            title: const Text('Tandai terakhir dibaca'),
            onTap: () => Navigator.pop(context, true),
          ),
          const SizedBox(height: 12),
        ],
      ),
    );
  }
}
