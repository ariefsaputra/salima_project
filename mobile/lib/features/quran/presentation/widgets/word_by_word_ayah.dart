import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_icons.dart';
import '../../data/models/quran_ayah.dart';
import '../../data/models/word_meaning.dart';
import '../../data/repositories/quran_repository.dart';
import '../providers/quran_provider.dart';
import '../providers/translation_provider.dart';
import '../screens/word_screen.dart';
import 'ayah_with_translation.dart';
import 'uthmani_text.dart';

/// Teks ayat dengan arti di bawah setiap kata, lalu terjemahan ayatnya. Jika
/// arti per kata tidak dapat dimuat, ayat tampil seperti biasa.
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
                text: ayah.words[index],
                // Penanda nomor ayat tidak boleh terpisah ke baris sendiri.
                ayahNumber: index == wordsCount - 1 ? ayah.words.last : null,
                meaning: meanings?[index],
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => WordScreen(
                      verse: (ayah.surahNumber, ayah.ayahNumber),
                      position: index + 1,
                    ),
                  ),
                ),
              ),
          ],
        ),
        if (isAnyHidden) ...[
          const SizedBox(height: 12),
          Text(
            '* Arti kata ini tidak ditampilkan karena sumbernya memuat '
            'penafsiran sifat Allah. Terjemahan ayatnya menurut '
            '${ref.watch(selectedTranslationProvider).value?.label}, tanpa '
            'diubah:',
            style: text.bodySmall,
          ),
        ],
        // Susunannya sama dengan tampilan per ayat.
        if (ayah.translation.isNotEmpty) ...[
          SizedBox(height: isAnyHidden ? 6 : 16),
          Text(ayah.translation, style: text.bodyMedium),
        ],
      ],
    );
  }
}

class _Word extends StatelessWidget {
  const _Word({
    required this.text,
    required this.ayahNumber,
    required this.meaning,
    required this.onTap,
  });

  final String text;
  final String? ayahNumber;

  /// Null selama dimuat.
  final WordMeaning? meaning;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return MergeSemantics(
      // Riak sentuhan tidak tertutup latar kartu ayat.
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(8),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              UthmaniText(text, ayahNumber: ayahNumber, height: 1.8),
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
        ),
      ),
    );
  }
}
