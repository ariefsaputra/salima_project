import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_icons.dart';
import '../../../memorize/data/memorize_scope.dart';
import '../../../memorize/presentation/memorize_screen.dart';
import '../../../progress/presentation/quran_progress_provider.dart';
import '../../data/models/last_read.dart';
import '../../data/models/quran_page.dart';
import '../../data/models/surah.dart';
import '../providers/bookmark_provider.dart';
import '../providers/last_read_provider.dart';
import '../providers/quran_audio_provider.dart';
import '../providers/quran_provider.dart';
import '../widgets/mushaf_reader_page.dart';
import '../widgets/quran_audio_bar.dart';
import '../widgets/word_detail_view.dart';
import 'bookmark_list_screen.dart';
import 'surah_detail_screen.dart';

enum _VerseAction { play, markLastRead, addBookmark, removeBookmark }

class QuranReaderScreen extends ConsumerStatefulWidget {
  const QuranReaderScreen({super.key, required this.initialPage, this.start})
    : isLookup = false;

  /// Membuka satu ayat dari hasil pencarian. Ayatnya ditandai, dan "terakhir
  /// dibaca" tidak berubah sampai pengguna menandainya sendiri.
  const QuranReaderScreen.lookup({
    super.key,
    required this.initialPage,
    required (int, int) verse,
  }) : start = verse,
       isLookup = true;

  /// Lama halaman terbuka sampai dihitung terbaca di Progress Mengaji.
  static const readAfter = Duration(seconds: 20);

  final int initialPage;

  /// Ayat `(surah, ayat)` yang dipilih pengguna di [initialPage]. Ayat ini bisa
  /// berada di tengah halaman, jadi posisi bacaan dimulai dari sini.
  final (int, int)? start;
  final bool isLookup;

  @override
  ConsumerState<QuranReaderScreen> createState() => _QuranReaderScreenState();
}

class _QuranReaderScreenState extends ConsumerState<QuranReaderScreen> {
  late final PageController _controller;
  late int _page;
  String? _selectedVerse;

  /// Apakah halaman yang dibuka dicatat sebagai "terakhir dibaca" dan dihitung
  /// di Progress Mengaji.
  late bool _tracksReading = !widget.isLookup;

  Timer? _readTimer;
  late final AppLifecycleListener _lifecycle;

  late final String? _foundVerse = switch (widget.start) {
    (final surah, final ayah) when widget.isLookup => '$surah:$ayah',
    _ => null,
  };

  @override
  void initState() {
    super.initState();
    _page = widget.initialPage.clamp(1, MushafPage.totalPages);
    _controller = PageController(initialPage: _page - 1);
    // Waktu saat layar HP mati atau aplikasi lain dibuka tidak dihitung.
    _lifecycle = AppLifecycleListener(
      onHide: () => _readTimer?.cancel(),
      onShow: _startReadTimer,
    );
    _startReadTimer();
  }

  @override
  void dispose() {
    _readTimer?.cancel();
    _lifecycle.dispose();
    _controller.dispose();
    super.dispose();
  }

  void _onPageChanged(int index) {
    setState(() {
      _page = index + 1;
      _selectedVerse = null;
    });
    _startReadTimer();

    // Halaman tetangga sering sudah termuat sebelum digeser ke sana.
    final page = ref.read(mushafPageProvider(_page)).value;
    if (page != null) unawaited(_rememberPage(page));
  }

  void _startReadTimer() {
    _readTimer?.cancel();
    if (_tracksReading) _readTimer = Timer(QuranReaderScreen.readAfter, _count);
  }

  void _count() {
    final page = ref.read(mushafPageProvider(_page)).value;
    final isShown =
        page != null &&
        !page.isEmpty &&
        ref.read(mushafFontProvider(_page)).hasValue &&
        (ModalRoute.of(context)?.isCurrent ?? true);

    // Halaman yang belum termuat atau tertutup layar lain menunggu lagi.
    if (!isShown) return _startReadTimer();
    unawaited(ref.read(quranProgressProvider.notifier).markPageRead(_page));
  }

  Future<void> _rememberPage(MushafPage page) async {
    if (!_tracksReading || page.isEmpty) return;

    final lastRead = await ref.read(lastReadProvider.future);
    if (!mounted || page.number != _page) return;

    final start = page.number == widget.initialPage ? widget.start : null;
    final chosen = page.words
        .where((word) => (word.surahNumber, word.ayahNumber) == start)
        .firstOrNull;

    if (chosen != null) {
      // Ayat sesudahnya di surah yang sama sudah lebih jauh dibaca.
      if (lastRead != null &&
          lastRead.pageNumber == page.number &&
          lastRead.surahNumber == chosen.surahNumber &&
          lastRead.ayahNumber >= chosen.ayahNumber) {
        return;
      }
      await _save(chosen);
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
    final action = await showModalBottomSheet<_VerseAction>(
      context: context,
      backgroundColor: AppColors.warmIvory,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (context) => _VerseSheet(
        title:
            '${_surahName(surahs, word.surahNumber)} · Ayat ${word.ayahNumber}',
        verse: (word.surahNumber, word.ayahNumber),
        position: word.position,
      ),
    );
    if (!mounted) return;

    setState(() => _selectedVerse = null);
    if (action == null) return;
    if (action == _VerseAction.play) return _play(word);

    final bookmarks = ref.read(bookmarksProvider.notifier);
    final String message;

    switch (action) {
      case _VerseAction.play:
        return;
      case _VerseAction.markLastRead:
        // Mulai dari sini pengguna membaca, bukan sekadar mengecek ayat.
        _tracksReading = true;
        _startReadTimer();
        await _save(word);
        message = 'Ditandai sebagai terakhir dibaca.';
      case _VerseAction.addBookmark:
        await bookmarks.add(
          word.surahNumber,
          word.ayahNumber,
          pageNumber: word.pageNumber,
        );
        message = 'Ayat disimpan ke bookmark.';
      case _VerseAction.removeBookmark:
        await bookmarks.remove(word.surahNumber, word.ayahNumber);
        message = 'Bookmark dihapus.';
    }
    if (!mounted) return;

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  void _play(MushafWord word) {
    final surah = ref
        .read(surahListProvider)
        .value
        ?.where((surah) => surah.number == word.surahNumber)
        .firstOrNull;
    if (surah == null) return;

    unawaited(
      ref.read(quranAudioProvider.notifier).playFrom(surah, word.ayahNumber),
    );
  }

  /// Jika halaman ini memuat beberapa surah, pengguna memilih dulu surahnya.
  Future<void> _playPage(MushafPage page) async {
    final starts = _surahStarts(page);
    if (starts.length == 1) return _play(starts.single);

    final surahs = ref.read(surahListProvider).value ?? const [];
    final chosen = await showModalBottomSheet<MushafWord>(
      context: context,
      backgroundColor: AppColors.warmIvory,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (context) => _SurahSheet(
        choices: [
          for (final word in starts)
            (name: _surahName(surahs, word.surahNumber), start: word),
        ],
      ),
    );
    if (mounted && chosen != null) _play(chosen);
  }

  /// Awal bacaan setiap surah di halaman ini: ayat pertama yang berawal di sini,
  /// bukan sambungan ayat halaman sebelumnya, kecuali tidak ada yang lain.
  static List<MushafWord> _surahStarts(MushafPage page) {
    final starts = <int, MushafWord>{};
    for (final word in page.words) {
      final start = starts[word.surahNumber];
      if (start == null || (start.position != 1 && word.position == 1)) {
        starts[word.surahNumber] = word;
      }
    }
    return starts.values.toList();
  }

  /// Membalik halaman saat bacaan berpindah ke halaman sebelah. Pengguna yang
  /// sedang melihat halaman lain dibiarkan di sana.
  void _followAudio(QuranAudio? previous, QuranAudio? next) {
    if (previous == null || next == null) return;
    final from = _verseOnPage(previous);
    final to = _verseOnPage(next);
    if (from == to || !_hasVerse(_page, from) || _hasVerse(_page, to)) return;

    for (final step in [1, -1]) {
      if (_hasVerse(_page + step, to)) return _turnPage(step);
    }
  }

  /// Basmalah pembuka tidak ada di data halaman, jadi diikuti lewat ayat 1.
  static String _verseOnPage(QuranAudio audio) =>
      audio.ayahNumber == QuranAudio.basmalah
      ? '${audio.surah.number}:1'
      : audio.verseKey;

  bool _hasVerse(int page, String verseKey) =>
      page >= 1 &&
      page <= MushafPage.totalPages &&
      (ref
              .read(mushafPageProvider(page))
              .value
              ?.words
              .any((word) => word.verseKey == verseKey) ??
          false);

  /// [step] 1 untuk halaman berikutnya, -1 untuk halaman sebelumnya.
  void _turnPage(int step) {
    _controller.animateToPage(
      _page - 1 + step,
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeInOut,
    );
  }

  /// Waktu di layar lain, termasuk mode hafalan, tidak dihitung sebagai waktu
  /// membaca. Hitungannya mulai lagi setelah kembali ke halaman ini.
  Future<void> _push(Widget screen) async {
    _readTimer?.cancel();
    await Navigator.push(
      context,
      MaterialPageRoute<void>(builder: (_) => screen),
    );
    if (mounted) _startReadTimer();
  }

  @override
  Widget build(BuildContext context) {
    final surahs = ref.watch(surahListProvider).value ?? const <Surah>[];
    final current = ref.watch(mushafPageProvider(_page)).value;

    ref.listen(mushafPageProvider(_page), (_, next) {
      final page = next.value;
      if (page != null && !next.isLoading) unawaited(_rememberPage(page));
    });

    ref.listen(
      quranAudioProvider,
      (previous, next) => _followAudio(previous, next),
    );
    final playing = ref.watch(
      quranAudioProvider.select((audio) => audio?.verseKey),
    );

    final first = current?.words.firstOrNull;
    final surah = surahs
        .where((surah) => surah.number == first?.surahNumber)
        .firstOrNull;

    return Scaffold(
      backgroundColor: AppColors.warmIvory,
      appBar: AppBar(
        centerTitle: true,
        actions: [
          IconButton(
            tooltip: 'Baca dengan terjemahan',
            icon: const Icon(AppIcons.translate),
            onPressed: surah == null
                ? null
                : () => _push(SurahDetailScreen(surah: surah)),
          ),
          IconButton(
            tooltip: 'Buka bookmark',
            icon: const Icon(AppIcons.bookmarkSimple),
            onPressed: () => _push(const BookmarkListScreen()),
          ),
          const SizedBox(width: 4),
        ],
        title: Column(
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
      // Selama murottal diputar, halaman tetap bisa digeser.
      bottomNavigationBar: playing != null
          ? const QuranAudioBar()
          : _ReaderBar(
              onNext: _page < MushafPage.totalPages ? () => _turnPage(1) : null,
              onPrevious: _page > 1 ? () => _turnPage(-1) : null,
              onPlay: first == null ? null : () => _playPage(current!),
              onMemorize: first == null
                  ? null
                  : () => _push(
                      MemorizeScreen(
                        initialPage: _page,
                        scope: const MemorizeScope.page(),
                      ),
                    ),
            ),
      body: SafeArea(
        // Mushaf dibuka dari kanan ke kiri.
        child: Directionality(
          textDirection: TextDirection.rtl,
          child: PageView.builder(
            controller: _controller,
            // Menyiapkan teks dan font halaman sebelum dan sesudahnya.
            allowImplicitScrolling: true,
            itemCount: MushafPage.totalPages,
            onPageChanged: _onPageChanged,
            itemBuilder: (context, index) => MushafReaderPage(
              number: index + 1,
              selectedVerse: _selectedVerse ?? playing ?? _foundVerse,
              onVerseTap: _onVerseTap,
            ),
          ),
        ),
      ),
    );
  }
}

/// Mushaf dibuka dari kanan ke kiri, jadi halaman berikutnya ada di kiri.
class _ReaderBar extends StatelessWidget {
  const _ReaderBar({
    required this.onNext,
    required this.onPrevious,
    required this.onPlay,
    required this.onMemorize,
  });

  final VoidCallback? onNext;
  final VoidCallback? onPrevious;
  final VoidCallback? onPlay;
  final VoidCallback? onMemorize;

  @override
  Widget build(BuildContext context) {
    final turn = IconButton.styleFrom(
      foregroundColor: AppColors.forestGreen,
      backgroundColor: AppColors.sage.withValues(alpha: 0.28),
      disabledBackgroundColor: AppColors.sage.withValues(alpha: 0.12),
    );

    return ColoredBox(
      color: AppColors.warmIvory,
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          child: Row(
            children: [
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 112),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.forestGreen,
                      backgroundColor: AppColors.cream,
                      side: const BorderSide(color: AppColors.softGold),
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                    ),
                    onPressed: onMemorize,
                    icon: const Icon(AppIcons.graduationCap, size: 20),
                    label: const Text('Hafalan'),
                  ),
                ),
              ),
              Expanded(
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  spacing: 8,
                  children: [
                    IconButton(
                      tooltip: 'Halaman berikutnya',
                      style: turn,
                      icon: const Icon(AppIcons.caretLeft),
                      onPressed: onNext,
                    ),
                    IconButton.filled(
                      tooltip: 'Putar murottal halaman ini',
                      iconSize: 26,
                      padding: const EdgeInsets.all(12),
                      icon: const Icon(AppIcons.playFill, color: Colors.white),
                      onPressed: onPlay,
                    ),
                    IconButton(
                      tooltip: 'Halaman sebelumnya',
                      style: turn,
                      icon: const Icon(AppIcons.caretRight),
                      onPressed: onPrevious,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Pilihan surah untuk diputar di halaman yang memuat beberapa surah.
class _SurahSheet extends StatelessWidget {
  const _SurahSheet({required this.choices});

  final List<({String name, MushafWord start})> choices;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Putar surah yang mana?',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 8),
            for (final (:name, :start) in choices)
              ListTile(
                leading: const Icon(
                  AppIcons.play,
                  color: AppColors.forestGreen,
                ),
                title: Text(name),
                subtitle: Text('Mulai dari ayat ${start.ayahNumber}'),
                onTap: () => Navigator.pop(context, start),
              ),
            const SizedBox(height: 12),
          ],
        ),
      ),
    );
  }
}

class _VerseSheet extends ConsumerWidget {
  const _VerseSheet({
    required this.title,
    required this.verse,
    required this.position,
  });

  final String title;
  final (int, int) verse;

  /// Urutan kata yang diketuk di dalam ayat.
  final int position;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final text = Theme.of(context).textTheme;
    final isBookmarked =
        ref
            .watch(bookmarksProvider)
            .value
            ?.verseKeys
            .contains('${verse.$1}:${verse.$2}') ??
        false;

    return SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(title, style: text.titleMedium),
          const SizedBox(height: 12),
          // Ayat terpanjang (2:282) harus tetap bisa digulir.
          Flexible(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: Column(
                children: [
                  WordDetailView(verse: verse, position: position),
                  ref
                      .watch(ayahProvider(verse))
                      .when(
                        loading: () => const Padding(
                          padding: EdgeInsets.all(12),
                          child: CircularProgressIndicator(),
                        ),
                        error: (_, _) => Text(
                          'Terjemahan belum dapat dimuat.',
                          style: text.bodySmall,
                        ),
                        data: (ayah) => Text(
                          ayah == null || ayah.translation.isEmpty
                              ? 'Terjemahan ayat ini belum tersedia.'
                              : ayah.translation,
                          style: text.bodyMedium,
                        ),
                      ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 8),
          ListTile(
            leading: const Icon(AppIcons.play, color: AppColors.forestGreen),
            title: const Text('Putar dari ayat ini'),
            onTap: () => Navigator.pop(context, _VerseAction.play),
          ),
          ListTile(
            leading: Icon(
              isBookmarked ? AppIcons.trash : AppIcons.bookmarkSimple,
              color: AppColors.forestGreen,
            ),
            title: Text(isBookmarked ? 'Hapus bookmark' : 'Simpan bookmark'),
            onTap: () => Navigator.pop(
              context,
              isBookmarked
                  ? _VerseAction.removeBookmark
                  : _VerseAction.addBookmark,
            ),
          ),
          ListTile(
            leading: const Icon(AppIcons.flag, color: AppColors.forestGreen),
            title: const Text('Tandai terakhir dibaca'),
            onTap: () => Navigator.pop(context, _VerseAction.markLastRead),
          ),
          const SizedBox(height: 12),
        ],
      ),
    );
  }
}
