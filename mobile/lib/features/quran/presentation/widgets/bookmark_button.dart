import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_icons.dart';
import '../providers/bookmark_provider.dart';

class BookmarkButton extends ConsumerWidget {
  const BookmarkButton({
    super.key,
    required this.surahNumber,
    required this.ayahNumber,
    this.pageNumber,
  });

  final int surahNumber;
  final int ayahNumber;
  final int? pageNumber;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isBookmarked = ref.watch(
      bookmarksProvider.select(
        (bookmarks) =>
            bookmarks.value?.verseKeys.contains('$surahNumber:$ayahNumber') ??
            false,
      ),
    );

    return IconButton(
      tooltip: isBookmarked
          ? 'Hapus bookmark ayat $ayahNumber'
          : 'Simpan bookmark ayat $ayahNumber',
      icon: Icon(
        isBookmarked ? AppIcons.bookmarkSimpleFill : AppIcons.bookmarkSimple,
        size: 20,
        color: isBookmarked ? AppColors.forestGreen : null,
      ),
      onPressed: () {
        final bookmarks = ref.read(bookmarksProvider.notifier);
        isBookmarked
            ? bookmarks.remove(surahNumber, ayahNumber)
            : bookmarks.add(surahNumber, ayahNumber, pageNumber: pageNumber);
      },
    );
  }
}
