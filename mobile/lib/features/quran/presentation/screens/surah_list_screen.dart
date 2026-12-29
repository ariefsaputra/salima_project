import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/network/api_exception.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/segmented_pill.dart';
import '../../../shell/main_tab.dart';
import '../../data/models/surah.dart';
import '../providers/last_read_provider.dart';
import '../providers/quran_provider.dart';
import '../widgets/juz_selector.dart';
import '../widgets/surah_list_item.dart';
import 'quran_reader_screen.dart';
import 'surah_detail_screen.dart';

class SurahListScreen extends ConsumerStatefulWidget {
  const SurahListScreen({super.key});

  @override
  ConsumerState<SurahListScreen> createState() => _SurahListScreenState();
}

class _SurahListScreenState extends ConsumerState<SurahListScreen> {
  static const _mushaf = 0;
  static const _surahs = 1;
  static const _juz = 2;

  final TextEditingController _searchController = TextEditingController();
  int _view = _surahs;
  bool _isSearching = false;
  String _query = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _toggleSearch() {
    setState(() {
      _isSearching = !_isSearching;
      _view = _surahs;
      _searchController.clear();
      _query = '';
    });
  }

  void _select(int view) {
    if (view == _mushaf) {
      _push(
        QuranReaderScreen(
          initialPage: ref.read(lastReadProvider).value?.pageNumber ?? 1,
        ),
      );
      return;
    }

    setState(() {
      _view = view;
      // Pencarian hanya untuk daftar surah.
      if (view == _juz) {
        _isSearching = false;
        _searchController.clear();
        _query = '';
      }
    });
  }

  void _push(Widget screen) {
    Navigator.push(context, MaterialPageRoute(builder: (_) => screen));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Al-Qur\'an'),
        actions: [
          IconButton(
            tooltip: _isSearching ? 'Tutup pencarian' : 'Cari surah',
            icon: Icon(
              _isSearching ? Icons.search_off_rounded : Icons.search_rounded,
            ),
            onPressed: _toggleSearch,
          ),
          IconButton(
            tooltip: 'Buka bookmark',
            icon: const Icon(Icons.bookmark_border_rounded),
            onPressed: () =>
                ref.read(mainTabProvider.notifier).open(MainTab.bookmarks),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
            child: SegmentedPill(
              labels: const ['Mushaf', 'Daftar Surah', 'Juz'],
              selected: _view,
              onSelected: _select,
            ),
          ),
          if (_isSearching) _buildSearchField(),
          Expanded(
            child: ref
                .watch(surahListProvider)
                .when(
                  loading: () =>
                      const Center(child: CircularProgressIndicator()),
                  error: (error, _) => _buildError(error),
                  data: (surahs) => _view == _juz
                      ? JuzSelector(surahs: surahs)
                      : _buildSurahs(surahs),
                ),
          ),
        ],
      ),
    );
  }

  Widget _buildSurahs(List<Surah> surahs) {
    final found = surahs.where((surah) => surah.matches(_query)).toList();
    if (found.isEmpty) return _buildEmptySearch();

    return RefreshIndicator(
      onRefresh: ref.read(surahListProvider.notifier).refresh,
      child: ListView.separated(
        padding: const EdgeInsets.only(bottom: 24),
        itemCount: found.length,
        separatorBuilder: (_, _) =>
            const Divider(height: 1, indent: 16, endIndent: 16),
        itemBuilder: (context, index) => SurahListItem(
          surah: found[index],
          onTap: () => _push(SurahDetailScreen(surah: found[index])),
        ),
      ),
    );
  }

  Widget _buildSearchField() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      child: TextField(
        controller: _searchController,
        autofocus: true,
        onChanged: (value) => setState(() => _query = value),
        decoration: InputDecoration(
          hintText: 'Cari nama atau nomor surah...',
          hintStyle: const TextStyle(
            color: AppColors.textSecondary,
            fontSize: 13,
          ),
          prefixIcon: const Icon(
            Icons.search_rounded,
            color: AppColors.textSecondary,
          ),
          suffixIcon: _query.isEmpty
              ? null
              : IconButton(
                  tooltip: 'Hapus kata pencarian',
                  onPressed: () {
                    _searchController.clear();
                    setState(() => _query = '');
                  },
                  icon: const Icon(Icons.close_rounded),
                ),
        ),
      ),
    );
  }

  Widget _buildEmptySearch() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.search_off_rounded,
              size: 42,
              color: AppColors.textSecondary,
            ),
            const SizedBox(height: 12),
            const Text(
              'Surah tidak ditemukan',
              style: TextStyle(
                fontWeight: FontWeight.w600,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 6),
            const Text(
              'Coba gunakan nama atau nomor surah.',
              textAlign: TextAlign.center,
              style: TextStyle(color: AppColors.textSecondary, fontSize: 12),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildError(Object error) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.cloud_off_rounded,
              size: 42,
              color: AppColors.textSecondary,
            ),
            const SizedBox(height: 12),
            const Text(
              'Daftar surah belum dapat dimuat.',
              style: TextStyle(
                color: AppColors.textPrimary,
                fontWeight: FontWeight.w600,
              ),
            ),
            if (error is ApiException) ...[
              const SizedBox(height: 6),
              Text(
                error.message,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: 12,
                ),
              ),
            ],
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: () => ref.invalidate(surahListProvider),
              icon: const Icon(Icons.refresh),
              label: const Text('Coba lagi'),
            ),
          ],
        ),
      ),
    );
  }
}
