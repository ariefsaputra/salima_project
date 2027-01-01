import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/network/api_exception.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_icons.dart';
import '../../data/models/quran_page.dart';
import '../providers/bookmark_provider.dart';
import '../providers/quran_provider.dart';
import 'mushaf_ornaments.dart';
import 'mushaf_page_view.dart';
import 'quran_message.dart';

/// Satu halaman mushaf beserta keadaan memuat dan gagalnya.
class MushafReaderPage extends ConsumerWidget {
  const MushafReaderPage({
    super.key,
    required this.number,
    this.selectedVerse,
    required this.onVerseTap,
    this.veil,
  });

  final int number;
  final String? selectedVerse;
  final ValueChanged<MushafWord> onVerseTap;

  /// Dipakai mode hafalan untuk menutup sebagian kata.
  final MushafVeil? Function(MushafPage page)? veil;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    void retry() {
      if (ref.read(surahListProvider).hasError) {
        ref.invalidate(surahListProvider);
      }
      ref.invalidate(mushafPageProvider(number));
    }

    final content = ref
        .watch(mushafPageProvider(number))
        .when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (error, _) => QuranMessage(
            icon: AppIcons.cloudSlash,
            title: 'Halaman $number belum dapat dimuat',
            message: error is ApiException
                ? error.message
                : 'Terjadi kesalahan saat menyiapkan halaman.',
            onRetry: retry,
          ),
          data: (page) {
            if (page.isEmpty) {
              return QuranMessage(
                icon: AppIcons.bookOpen,
                title: 'Halaman $number belum tersedia',
                message: 'Teks halaman ini belum ada di server Salima.',
                onRetry: retry,
              );
            }

            final font = ref.watch(mushafFontProvider(number)).value;
            if (font == null) {
              return const Center(child: CircularProgressIndicator());
            }

            return Column(
              children: [
                if (!page.isComplete) const _IncompleteNotice(),
                Expanded(
                  child: MushafPageView(
                    page: page,
                    font: font,
                    selectedVerse: selectedVerse,
                    bookmarkedVerses:
                        ref.watch(bookmarksProvider).value?.verseKeys ??
                        const {},
                    onVerseTap: onVerseTap,
                    veil: veil?.call(page),
                  ),
                ),
              ],
            );
          },
        );

    return MushafSheet(number: number, child: content);
  }
}

class _IncompleteNotice extends StatelessWidget {
  const _IncompleteNotice();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 4),
      padding: const EdgeInsets.all(8),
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
