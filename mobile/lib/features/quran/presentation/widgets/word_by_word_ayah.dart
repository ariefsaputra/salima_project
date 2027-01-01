import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_icons.dart';
import '../../data/models/quran_ayah.dart';
import '../../data/models/word_meaning.dart';
import '../../data/repositories/quran_repository.dart';
import '../providers/quran_provider.dart';
import '../providers/translation_provider.dart';
import 'ayah_with_translation.dart';
import 'mushaf_page_view.dart';
import 'translation_remark.dart';

/// Teks ayat dengan arti di bawah setiap kata. Jika artinya tidak dapat dimuat,
/// ayat tetap tampil dengan terjemahan biasa.
class WordByWordAyah extends ConsumerWidget {
  const WordByWordAyah({super.key, required this.ayah});

  final QuranAyah ayah;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final text = Theme.of(context).textTheme;
    final provider = wordMeaningsProvider((
      ayah.surahNumber,
      ayahChunk(ayah.ayahNumber),
    ));
    final chunk = ref.watch(provider);
    final meanings = chunk.value?[ayah.ayahNumber];
    // Tanpa penanda nomor ayat di akhir.
    final wordsCount = ayah.words.length - 1;

    // Jumlah yang berbeda akan memasangkan arti dengan kata yang salah.
    if (!chunk.isLoading && meanings?.length != wordsCount) {
      final isFirstInChunk =
          (ayah.ayahNumber - 1) % QuranRepository.ayahsPerChunk == 0;

      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Cukup sekali per bagian, karena semua ayatnya gagal bersamaan.
          if (isFirstInChunk) ...[
            Text(
              'Arti per kata belum dapat dimuat, jadi terjemahan per ayat yang '
              'ditampilkan.',
              style: text.bodySmall,
            ),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: () => ref.invalidate(provider),
                icon: const Icon(AppIcons.arrowClockwise),
                label: const Text('Muat arti per kata'),
              ),
            ),
          ],
          AyahWithTranslation(ayah: ayah),
        ],
      );
    }

    final isAnyHidden = meanings?.any((word) => word.isHidden) ?? false;
    final isAnyMissing = meanings?.any((word) => word.text == null) ?? false;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          textDirection: TextDirection.rtl,
          spacing: 14,
          runSpacing: 10,
          children: [
            for (var index = 0; index < wordsCount; index++)
              _Word(
                // Penanda nomor ayat tidak boleh terpisah ke baris sendiri.
                text: index == wordsCount - 1
                    ? '${ayah.words[index]} ${ayah.words.last}'
                    : ayah.words[index],
                meaning: meanings?[index],
              ),
          ],
        ),
        if (isAnyHidden) ...[
          const SizedBox(height: 12),
          Text(
            '* Arti kata ini tidak ditampilkan karena sumbernya memuat '
            'penafsiran sifat Allah. '
            '${ayah.remark == null ? 'Terjemahan ayatnya menurut '
                      '${ref.watch(selectedTranslationProvider).value?.label}, '
                      'tanpa diubah:' : 'Terjemahan ayatnya:'}',
            style: text.bodySmall,
          ),
        ],
        // Supaya ayat yang artinya tidak lengkap tetap dapat dipahami.
        if (isAnyMissing && ayah.translation.isNotEmpty) ...[
          const SizedBox(height: 6),
          Text(ayah.translation, style: text.bodyMedium),
          TranslationRemark(ayah.remark),
        ],
      ],
    );
  }
}

class _Word extends StatelessWidget {
  const _Word({required this.text, required this.meaning});

  final String text;

  /// Null selama dimuat.
  final WordMeaning? meaning;

  @override
  Widget build(BuildContext context) {
    return MergeSemantics(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            text,
            textDirection: TextDirection.rtl,
            style: const TextStyle(
              fontFamily: MushafFont.uthmani,
              fontSize: 26,
              height: 1.8,
              color: AppColors.textPrimary,
            ),
          ),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 120),
            child: Text(
              switch (meaning) {
                (text: _, isHidden: true) => '*',
                final meaning => meaning?.text ?? '',
              },
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
        ],
      ),
    );
  }
}
