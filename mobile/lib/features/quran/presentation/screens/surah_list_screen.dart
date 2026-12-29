import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/network/api_exception.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_icons.dart';
import '../../../../core/widgets/menu_card.dart';
import '../../../../core/widgets/segmented_pill.dart';
import '../../../tafsir/presentation/tafsir_kitab_screen.dart';
import '../../data/models/surah.dart';
import '../providers/last_read_provider.dart';
import '../providers/quran_provider.dart';
import '../widgets/juz_selector.dart';
import '../widgets/surah_list_item.dart';
import 'bookmark_list_screen.dart';
import 'quran_reader_screen.dart';
import 'surah_detail_screen.dart';
import 'verse_search_screen.dart';

class SurahListScreen extends ConsumerStatefulWidget {
  const SurahListScreen({super.key});

  @override
  ConsumerState<SurahListScreen> createState() => _SurahListScreenState();
}

class _SurahListScreenState extends ConsumerState<SurahListScreen> {
  static const _mushaf = 0;
  static const _surahs = 1;
  static const _juz = 2;

  int _view = _surahs;
  void _select(int view) {
    if (view == _mushaf) {
      _push(
        QuranReaderScreen(
          initialPage: ref.read(lastReadProvider).value?.pageNumber ?? 1,
        ),
      );
      return;
    }

    setState(() => _view = view);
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
            tooltip: 'Cari ayat atau surah',
            icon: const Icon(AppIcons.magnifyingGlass),
            onPressed: () => _push(const VerseSearchScreen()),
          ),
          IconButton(
            tooltip: 'Buka bookmark',
            icon: const Icon(AppIcons.bookmarkSimple),
            onPressed: () => _push(const BookmarkListScreen()),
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
    return RefreshIndicator(
      onRefresh: ref.read(surahListProvider.notifier).refresh,
      child: ListView.separated(
        padding: const EdgeInsets.only(bottom: 24),
        itemCount: surahs.length + 1,
        separatorBuilder: (_, index) => index == 0
            ? const SizedBox.shrink()
            : const Divider(height: 1, indent: 16, endIndent: 16),
        itemBuilder: (context, index) => index == 0
            ? Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: MenuCard(
                  icon: AppIcons.bookBookmark,
                  title: 'Tafsir Al-Qur\'an',
                  subtitle: 'Penjelasan ayat dari kitab para ulama',
                  onTap: () => _push(const TafsirKitabScreen()),
                ),
              )
            : SurahListItem(
                surah: surahs[index - 1],
                onTap: () => _push(SurahDetailScreen(surah: surahs[index - 1])),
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
              AppIcons.cloudSlash,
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
              icon: const Icon(AppIcons.arrowClockwise),
              label: const Text('Coba lagi'),
            ),
          ],
        ),
      ),
    );
  }
}
