import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_icons.dart';
import '../../../../core/widgets/icon_tile.dart';
import '../../data/models/bookmark.dart';
import '../providers/bookmark_provider.dart';
import '../providers/quran_provider.dart';
import 'quran_reader_screen.dart';

class BookmarkListScreen extends ConsumerWidget {
  const BookmarkListScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      appBar: AppBar(title: const Text('Bookmark')),
      body: ref
          .watch(bookmarksProvider)
          .when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (_, _) =>
                const Center(child: Text('Bookmark tidak dapat dibaca.')),
            data: (bookmarks) => Column(
              children: [
                if (bookmarks.syncFailed && bookmarks.pending.isNotEmpty)
                  const _NotSyncedNotice(),
                Expanded(
                  child: bookmarks.items.isEmpty
                      ? const _Empty()
                      : RefreshIndicator(
                          onRefresh: ref.read(bookmarksProvider.notifier).sync,
                          child: ListView.separated(
                            physics: const AlwaysScrollableScrollPhysics(),
                            padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                            itemCount: bookmarks.items.length,
                            separatorBuilder: (_, _) =>
                                const SizedBox(height: 10),
                            itemBuilder: (context, index) => _BookmarkItem(
                              key: ValueKey(bookmarks.items[index].verseKey),
                              bookmark: bookmarks.items[index],
                            ),
                          ),
                        ),
                ),
              ],
            ),
          ),
    );
  }
}

class _BookmarkItem extends ConsumerWidget {
  const _BookmarkItem({super.key, required this.bookmark});

  final Bookmark bookmark;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final text = Theme.of(context).textTheme;
    final Bookmark(:surahNumber, :ayahNumber) = bookmark;
    final surah = ref
        .watch(surahListProvider)
        .value
        ?.where((surah) => surah.number == surahNumber)
        .firstOrNull;
    final ayah = ref.watch(ayahProvider((surahNumber, ayahNumber))).value;
    final page = bookmark.pageNumber ?? ayah?.pageNumber;
    final title =
        '${surah?.nameLatin ?? 'Surah $surahNumber'} · Ayat $ayahNumber';

    void showMessage(String message, {SnackBarAction? action}) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(content: Text(message), action: action, persist: false),
        );
    }

    final tile = ListTile(
      contentPadding: const EdgeInsets.fromLTRB(14, 4, 6, 4),
      leading: const IconTile.gold(AppIcons.bookmarkSimpleFill),
      title: Text(title, style: text.titleMedium),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (ayah != null && ayah.translation.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              ayah.translation,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: text.bodyMedium,
            ),
          ],
          if (page != null) ...[
            const SizedBox(height: 4),
            Text('Halaman $page', style: text.bodySmall),
          ],
        ],
      ),
      trailing: IconButton(
        tooltip: 'Hapus bookmark $title',
        icon: const Icon(AppIcons.trash),
        onPressed: () {
          // Baris ini sudah hilang saat "Urungkan" ditekan.
          final bookmarks = ref.read(bookmarksProvider.notifier);
          bookmarks.remove(surahNumber, ayahNumber);
          showMessage(
            'Bookmark dihapus.',
            action: SnackBarAction(
              label: 'Urungkan',
              onPressed: () =>
                  bookmarks.add(surahNumber, ayahNumber, pageNumber: page),
            ),
          );
        },
      ),
      onTap: page == null
          ? () => showMessage(
              'Halaman ayat ini belum diketahui. Coba lagi saat online.',
            )
          : () => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => QuranReaderScreen(
                  initialPage: page,
                  start: (surahNumber, ayahNumber),
                ),
              ),
            ),
    );

    return Card(clipBehavior: Clip.antiAlias, child: tile);
  }
}

class _NotSyncedNotice extends StatelessWidget {
  const _NotSyncedNotice();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: AppColors.softGold.withValues(alpha: 0.35),
        borderRadius: BorderRadius.circular(10),
      ),
      child: const Text(
        'Perubahan terakhir tersimpan di HP dan akan dikirim ke server saat '
        'tersambung.',
        style: TextStyle(fontSize: 12),
      ),
    );
  }
}

class _Empty extends StatelessWidget {
  const _Empty();

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;

    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          children: [
            const Icon(
              AppIcons.bookmarkSimple,
              size: 42,
              color: AppColors.textSecondary,
            ),
            const SizedBox(height: 12),
            Text('Belum ada bookmark', style: text.titleMedium),
            const SizedBox(height: 6),
            Text(
              'Ketuk sebuah ayat di mushaf, lalu pilih "Simpan bookmark".',
              textAlign: TextAlign.center,
              style: text.bodyMedium,
            ),
          ],
        ),
      ),
    );
  }
}
