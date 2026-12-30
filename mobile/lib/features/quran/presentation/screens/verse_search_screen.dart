import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/network/api_exception.dart';
import '../../../../core/theme/app_icons.dart';
import '../../../../core/theme/app_palette.dart';
import '../../../shell/main_menu_bar.dart';
import '../../../shell/main_tab.dart';
import '../../data/models/indonesian_translation.dart';
import '../../data/models/surah.dart';
import '../../data/models/verse_search.dart';
import '../../data/search_matcher.dart';
import '../providers/quran_provider.dart';
import '../providers/translation_provider.dart';
import '../providers/verse_search_provider.dart';
import '../widgets/found_verse_card.dart';
import '../widgets/quran_message.dart';
import '../widgets/result_pager.dart';
import '../widgets/surah_filter_sheet.dart';
import '../widgets/surah_list_item.dart';
import 'bookmark_list_screen.dart';
import 'quran_reader_screen.dart';
import 'surah_detail_screen.dart';

enum _Tab {
  verses('Ayat', AppIcons.bookOpen),
  surahs('Surah', AppIcons.listBullets),
  translations('Terjemah', AppIcons.translate);

  const _Tab(this.label, this.icon);

  final String label;
  final IconData icon;
}

class VerseSearchScreen extends ConsumerStatefulWidget {
  const VerseSearchScreen({super.key});

  @override
  ConsumerState<VerseSearchScreen> createState() => _VerseSearchScreenState();
}

class _VerseSearchScreenState extends ConsumerState<VerseSearchScreen> {
  static const _typingPause = Duration(milliseconds: 450);

  /// Batas panjang kata kunci di backend.
  static const _maxQueryLength = 500;

  final _controller = TextEditingController();
  Timer? _typing;
  String _query = '';

  /// Null selama pengguna belum memilih, supaya nama surah yang diketik
  /// langsung menampilkan surahnya jika tidak ada ayat yang cocok.
  _Tab? _chosenTab;
  Surah? _surah;
  SearchTranslation _translation = SearchTranslation.indonesian;
  int _versePage = 1;
  int _translationPage = 1;

  @override
  void dispose() {
    _typing?.cancel();
    _controller.dispose();
    super.dispose();
  }

  void _onChanged(String text) {
    _typing?.cancel();
    if (text.trim().isEmpty) return _search(text);
    _typing = Timer(_typingPause, () => _search(text));
  }

  void _search(String text) {
    _typing?.cancel();
    final query = text.trim();
    if (query == _query) return;

    setState(() {
      _query = query;
      _versePage = 1;
      _translationPage = 1;
      if (query.isEmpty) _chosenTab = null;
    });
  }

  void _clear() {
    _controller.clear();
    _search('');
  }

  void _filterBy(Surah? surah) => setState(() {
    _surah = surah;
    _versePage = 1;
    _translationPage = 1;
  });

  Future<void> _openFilter(List<Surah> surahs) async {
    final choice = await showSurahFilter(
      context,
      surahs: surahs,
      selected: _surah,
    );
    if (choice != null && mounted) _filterBy(choice.surah);
  }

  void _push(Widget screen) {
    Navigator.push(context, MaterialPageRoute(builder: (_) => screen));
  }

  void _openVerse(FoundVerse verse) {
    final page = verse.pageNumber;
    if (page == null) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(content: Text('Halaman ayat ini belum diketahui.')),
        );
      return;
    }
    _push(
      QuranReaderScreen.lookup(
        initialPage: page,
        verse: (verse.surahNumber, verse.ayahNumber),
      ),
    );
  }

  VerseSearchRequest _request(int translationId, int page) => (
    query: _query,
    translationId: translationId,
    surahNumber: _surah?.number,
    page: page,
  );

  @override
  Widget build(BuildContext context) {
    final surahs = ref.watch(surahListProvider).value ?? const <Surah>[];
    final foundSurahs = _query.isEmpty
        ? const <Surah>[]
        : surahs.where((surah) => surah.matches(_query)).toList();

    final indonesian =
        ref.watch(selectedTranslationProvider).value ??
        IndonesianTranslation.standard;
    final translationId = _translation.id ?? indonesian.id;

    // Server menolak kata kunci yang lebih pendek dari dua huruf.
    final canSearchVerses = SearchMatcher(_query).length >= 2;
    AsyncValue<VerseSearchResult>? watch(int translationId, int page) =>
        canSearchVerses
        ? ref.watch(verseSearchProvider(_request(translationId, page)))
        : null;

    // Halaman pertama selalu dipantau: jumlah di tab tidak hilang saat
    // berpindah halaman.
    final firstVerses = watch(indonesian.id, 1);
    final firstTranslations = watch(translationId, 1);

    final noVerses =
        !canSearchVerses ||
        firstVerses!.hasError ||
        firstVerses.value?.totalVerses == 0;
    final tab =
        _chosenTab ??
        (noVerses && foundSurahs.isNotEmpty ? _Tab.surahs : _Tab.verses);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Pencarian Ayat'),
        actions: [
          IconButton(
            tooltip: 'Buka bookmark',
            icon: const Icon(AppIcons.bookmarkSimple),
            onPressed: () => _push(const BookmarkListScreen()),
          ),
          const SizedBox(width: 4),
        ],
      ),
      bottomNavigationBar: MainMenuBar(
        current: MainTab.quran,
        onSelected: (tab) {
          ref.read(mainTabProvider.notifier).open(tab);
          Navigator.of(context).popUntil((route) => route.isFirst);
        },
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
            child: _buildField(),
          ),
          if (_query.isEmpty)
            const Expanded(child: _Hint())
          else ...[
            _Tabs(
              selected: tab,
              counts: {
                _Tab.verses: canSearchVerses
                    ? firstVerses?.value?.totalVerses
                    : 0,
                _Tab.surahs: foundSurahs.length,
                _Tab.translations: canSearchVerses
                    ? firstTranslations?.value?.totalVerses
                    : 0,
              },
              onSelected: (tab) => setState(() => _chosenTab = tab),
            ),
            Expanded(
              child: switch (tab) {
                _Tab.surahs => _buildSurahs(foundSurahs),
                _Tab.verses => _buildVerses(
                  surahs,
                  request: _request(indonesian.id, _versePage),
                  result: watch(indonesian.id, _versePage),
                  onPage: (page) => setState(() => _versePage = page),
                ),
                _Tab.translations => _buildVerses(
                  surahs,
                  request: _request(translationId, _translationPage),
                  result: watch(translationId, _translationPage),
                  onPage: (page) => setState(() => _translationPage = page),
                  translationOnly: true,
                ),
              },
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildField() {
    return ValueListenableBuilder(
      valueListenable: _controller,
      builder: (context, value, _) => TextField(
        controller: _controller,
        autofocus: true,
        textInputAction: TextInputAction.search,
        inputFormatters: [LengthLimitingTextInputFormatter(_maxQueryLength)],
        onChanged: _onChanged,
        onSubmitted: _search,
        decoration: InputDecoration(
          hintText: 'Cari kata, surah, atau nomor ayat',
          hintStyle: TextStyle(
            color: AppPalette.of(context).textSecondary,
            fontSize: 14,
          ),
          prefixIcon: const Icon(AppIcons.magnifyingGlass),
          suffixIcon: value.text.isEmpty
              ? null
              : IconButton(
                  tooltip: 'Hapus kata pencarian',
                  icon: const Icon(AppIcons.x, size: 20),
                  onPressed: _clear,
                ),
        ),
      ),
    );
  }

  Widget _buildSurahs(List<Surah> found) {
    if (found.isEmpty) {
      return const _Notice(
        title: 'Surah tidak ditemukan',
        message: 'Coba nama, arti nama, atau nomor surah.',
      );
    }

    return ListView.separated(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: const EdgeInsets.only(top: 8, bottom: 24),
      itemCount: found.length,
      separatorBuilder: (_, _) =>
          const Divider(height: 1, indent: 16, endIndent: 16),
      itemBuilder: (context, index) => SurahListItem(
        surah: found[index],
        onTap: () => _push(SurahDetailScreen(surah: found[index])),
      ),
    );
  }

  Widget _buildVerses(
    List<Surah> surahs, {
    required VerseSearchRequest request,
    required AsyncValue<VerseSearchResult>? result,
    required ValueChanged<int> onPage,
    bool translationOnly = false,
  }) {
    final loaded = result?.value;

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 4, 0),
          child: Row(
            children: [
              Expanded(
                child: loaded == null
                    ? const SizedBox.shrink()
                    : _Summary(result: loaded),
              ),
              IconButton(
                tooltip: 'Saring menurut surah',
                icon: Icon(
                  AppIcons.funnel,
                  color: Theme.of(context).colorScheme.primary,
                ),
                onPressed: surahs.isEmpty ? null : () => _openFilter(surahs),
              ),
            ],
          ),
        ),
        if (translationOnly || _surah != null)
          Align(
            alignment: Alignment.centerLeft,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 4),
              child: Wrap(
                spacing: 8,
                children: [
                  if (translationOnly)
                    for (final translation in SearchTranslation.values)
                      ChoiceChip(
                        label: Text(translation.label),
                        selected: translation == _translation,
                        showCheckmark: false,
                        side: BorderSide(color: AppPalette.of(context).border),
                        onSelected: (_) => setState(() {
                          _translation = translation;
                          _translationPage = 1;
                        }),
                      ),
                  if (_surah case final surah?)
                    InputChip(
                      label: Text(surah.nameLatin),
                      side: BorderSide(color: AppPalette.of(context).border),
                      deleteIcon: const Icon(AppIcons.x, size: 16),
                      deleteButtonTooltipMessage: 'Cari di semua surah',
                      onPressed: () => _openFilter(surahs),
                      onDeleted: () => _filterBy(null),
                    ),
                ],
              ),
            ),
          ),
        Expanded(
          child: switch (result) {
            null => const _Notice(
              title: 'Kata kunci terlalu pendek',
              message: 'Ketik minimal dua huruf untuk mencari ayat.',
            ),
            AsyncValue(isLoading: true) => const Center(
              child: CircularProgressIndicator(),
            ),
            AsyncValue(value: final value?) =>
              value.verses.isEmpty
                  ? _buildNoVerses(value)
                  : _buildResults(value, surahs, onPage, translationOnly),
            AsyncValue(:final error) => QuranMessage(
              icon: AppIcons.cloudSlash,
              title: 'Pencarian belum berhasil',
              message: error is ApiException
                  ? error.message
                  : 'Terjadi kesalahan saat mencari ayat.',
              onRetry: () => ref.invalidate(verseSearchProvider(request)),
            ),
          },
        ),
      ],
    );
  }

  Widget _buildNoVerses(VerseSearchResult result) => _Notice(
    title: 'Ayat tidak ditemukan',
    message: result.isIndexComplete
        ? 'Coba kata lain${_surah == null ? '' : ' atau cari di semua surah'}.'
        : 'Server Salima baru memuat ${result.indexedSurahs} dari 114 surah, '
              'jadi ayat yang Anda cari mungkin ada tetapi belum tersedia.',
  );

  Widget _buildResults(
    VerseSearchResult result,
    List<Surah> surahs,
    ValueChanged<int> onPage,
    bool translationOnly,
  ) {
    final names = {for (final surah in surahs) surah.number: surah.nameLatin};
    final matcher = result.isVerseKey ? null : SearchMatcher(result.query);

    return ListView.separated(
      // Hasil baru selalu dimulai dari atas.
      key: ValueKey((result, translationOnly)),
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
      itemCount: result.verses.length + 1,
      separatorBuilder: (_, _) => const SizedBox(height: 10),
      itemBuilder: (context, index) {
        if (index == result.verses.length) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ResultPager(result: result, onSelected: onPage),
              if (!result.isIndexComplete)
                Text(
                  'Server Salima baru memuat ${result.indexedSurahs} dari 114 '
                  'surah.',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
            ],
          );
        }

        final verse = result.verses[index];
        return FoundVerseCard(
          verse: verse,
          surahName: names[verse.surahNumber] ?? 'Surah ${verse.surahNumber}',
          matcher: matcher,
          translationOnly: translationOnly,
          onTap: () => _openVerse(verse),
        );
      },
    );
  }
}

class _Tabs extends StatelessWidget {
  const _Tabs({
    required this.selected,
    required this.counts,
    required this.onSelected,
  });

  final _Tab selected;

  /// Null selama jumlahnya belum diketahui.
  final Map<_Tab, int?> counts;
  final ValueChanged<_Tab> onSelected;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final palette = AppPalette.of(context);

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(
        children: [
          for (final tab in _Tab.values) ...[
            if (tab != _Tab.values.first) const SizedBox(width: 8),
            Semantics(
              button: true,
              selected: tab == selected,
              child: Material(
                color: tab == selected ? colors.primary : palette.card,
                shape: StadiumBorder(
                  side: BorderSide(
                    color: tab == selected ? colors.primary : palette.border,
                  ),
                ),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: () => onSelected(tab),
                  child: Container(
                    constraints: const BoxConstraints(minHeight: 44),
                    padding: const EdgeInsets.symmetric(horizontal: 11),
                    child: Row(
                      children: [
                        Icon(
                          tab.icon,
                          size: 18,
                          color: tab == selected
                              ? colors.onPrimary
                              : colors.primary,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          switch (counts[tab]) {
                            null => tab.label,
                            final count => '${tab.label} ($count)',
                          },
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: tab == selected
                                ? colors.onPrimary
                                : colors.onSurface,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _Summary extends StatelessWidget {
  const _Summary({required this.result});

  final VerseSearchResult result;

  @override
  Widget build(BuildContext context) {
    return Text.rich(
      TextSpan(
        text:
            'Ditemukan ${result.totalVerses} ayat '
            '${result.isVerseKey ? 'untuk nomor' : 'dengan kata'} ',
        children: [
          TextSpan(
            text: '“${result.query}”',
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
        ],
      ),
      maxLines: 2,
      overflow: TextOverflow.ellipsis,
      style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 13),
    );
  }
}

class _Hint extends StatelessWidget {
  const _Hint();

  @override
  Widget build(BuildContext context) => const _Notice(
    title: 'Cari di Al-Qur\'an',
    message:
        'Ketik kata dalam terjemahan seperti "sabar", potongan ayat dalam '
        'huruf Arab, nama surah, atau nomor ayat seperti 2:153.',
  );
}

class _Notice extends StatelessWidget {
  const _Notice({required this.title, required this.message});

  final String title;
  final String message;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;

    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          children: [
            Icon(
              AppIcons.magnifyingGlass,
              size: 42,
              color: AppPalette.of(context).textSecondary,
            ),
            const SizedBox(height: 12),
            Text(title, style: text.titleMedium, textAlign: TextAlign.center),
            const SizedBox(height: 6),
            Text(
              message,
              textAlign: TextAlign.center,
              style: text.bodyMedium?.copyWith(
                color: AppPalette.of(context).textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
