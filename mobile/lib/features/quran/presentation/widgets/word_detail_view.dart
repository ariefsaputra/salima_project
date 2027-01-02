import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../data/models/word_detail.dart';
import '../providers/quran_provider.dart';
import '../screens/word_screen.dart';
import 'mushaf_page_view.dart';

/// Arti, susunan, dan akar kata yang diketuk di mushaf.
class WordDetailView extends ConsumerWidget {
  const WordDetailView({
    super.key,
    required this.verse,
    required this.position,
    this.showsRelated = true,
  });

  final (int, int) verse;
  final int position;

  /// Tombol ke daftar kata seakar. Tidak perlu di layar daftarnya sendiri.
  final bool showsRelated;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final words = ref.watch(verseWordsProvider(verse));
    final word = words.value
        ?.where((word) => word.position == position)
        .firstOrNull;
    if (word != null) {
      return _Details(
        word: word,
        onShowRelated: showsRelated
            ? () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => WordScreen(verse: verse, position: position),
                ),
              )
            : null,
      );
    }

    return switch (words) {
      AsyncValue(isLoading: true) => const Padding(
        padding: EdgeInsets.only(bottom: 12),
        child: LinearProgressIndicator(),
      ),
      AsyncValue(hasError: true) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Text(
          'Susunan kata belum dapat dimuat.',
          style: Theme.of(context).textTheme.bodySmall,
        ),
      ),
      // Nomor ayat, atau server yang belum menyediakan data kata.
      _ => const SizedBox.shrink(),
    };
  }
}

class _Details extends StatelessWidget {
  const _Details({required this.word, required this.onShowRelated});

  final WordDetail word;
  final VoidCallback? onShowRelated;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final root = word.root;

    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.surface,
        border: Border.all(color: AppColors.border),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            word.text,
            textAlign: TextAlign.center,
            textDirection: TextDirection.rtl,
            style: const TextStyle(
              fontFamily: MushafFont.uthmani,
              fontSize: 32,
              height: 1.7,
              color: AppColors.forestGreen,
            ),
          ),
          if (word.transliteration case final latin?)
            Text(latin, textAlign: TextAlign.center, style: text.bodySmall),
          const SizedBox(height: 4),
          if (word.meaning case final meaning?)
            Text(meaning, textAlign: TextAlign.center, style: text.titleMedium)
          else if (word.isMeaningHidden)
            Text(
              'Arti per kata tidak ditampilkan karena sumbernya memuat '
              'penafsiran sifat Allah. Bacalah terjemahan ayatnya di bawah.',
              textAlign: TextAlign.center,
              style: text.bodySmall,
            ),
          if (word.segments.isNotEmpty) ...[
            const Divider(height: 22),
            Text('Tersusun dari', style: text.bodySmall),
            for (final segment in word.segments)
              _Row(arabic: segment.text, label: segment.label),
          ],
          if (root != null) ...[
            const Divider(height: 22),
            Text('Asal kata', style: text.bodySmall),
            if (word.baseForm case final base?)
              _Row(arabic: base, label: 'Bentuk dasar'),
            _Row(
              arabic: root,
              label: 'Akar (${word.rootWordsCount} kata seakar)',
            ),
            if (onShowRelated case final onPressed?)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: FilledButton(
                  onPressed: onPressed,
                  child: const Text('Lihat surah dan ayat kata seakar'),
                ),
              ),
          ],
          if (word.segments.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                'Susunan dan akar: Quranic Arabic Corpus, corpus.quran.com',
                style: text.bodySmall?.copyWith(fontSize: 11),
              ),
            ),
        ],
      ),
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({required this.arabic, required this.label});

  final String arabic;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(label, style: Theme.of(context).textTheme.bodyMedium),
        ),
        const SizedBox(width: 12),
        // Ejaan korpus memakai sukun U+0652, yang di font mushaf berarti huruf
        // tidak dibaca. Karena itu dipakai font Arab biasa.
        Text(
          arabic,
          textDirection: TextDirection.rtl,
          style: const TextStyle(
            fontFamily: AppTypography.arabicFont,
            fontSize: 24,
            height: 1.7,
          ),
        ),
      ],
    );
  }
}
