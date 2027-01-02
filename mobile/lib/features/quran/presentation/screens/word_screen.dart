import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/network/api_exception.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_icons.dart';
import '../../../../core/widgets/segmented_pill.dart';
import '../../data/models/related_words.dart';
import '../../data/models/surah.dart';
import '../providers/quran_provider.dart';
import '../widgets/quran_message.dart';
import '../widgets/uthmani_text.dart';
import '../widgets/word_detail_view.dart';
import 'quran_reader_screen.dart';

/// Arti dan susunan satu kata, lalu surah dan ayat semua kata yang seakar.
class WordScreen extends ConsumerStatefulWidget {
  const WordScreen({super.key, required this.verse, required this.position});

  final (int, int) verse;

  /// Urutan kata di dalam ayat, mulai dari 1.
  final int position;

  @override
  ConsumerState<WordScreen> createState() => _WordScreenState();
}

class _WordScreenState extends ConsumerState<WordScreen> {
  WordMatch _match = WordMatch.root;

  RelatedWordsKey _key(int page) => (
    verse: widget.verse,
    position: widget.position,
    match: _match,
    page: page,
  );

  void _open(RelatedWord word) {
    final page = word.pageNumber;
    if (page == null) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(content: Text('Halaman ayat ini belum diketahui.')),
        );
      return;
    }
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => QuranReaderScreen.lookup(
          initialPage: page,
          verse: (word.surahNumber, word.ayahNumber),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final (surah, ayah) = widget.verse;
    final names = <int, String>{
      for (final item in ref.watch(surahListProvider).value ?? const <Surah>[])
        item.number: item.nameLatin,
    };
    final word = ref
        .watch(verseWordsProvider(widget.verse))
        .value
        ?.where((word) => word.position == widget.position)
        .firstOrNull;

    return Scaffold(
      appBar: AppBar(
        title: Text('${names[surah] ?? 'Surah $surah'} · Ayat $ayah'),
      ),
      body: CustomScrollView(
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            sliver: SliverToBoxAdapter(
              child: WordDetailView(
                verse: widget.verse,
                position: widget.position,
                showsRelated: false,
              ),
            ),
          ),
          if (word?.root != null) ..._buildRelated(names),
        ],
      ),
    );
  }

  List<Widget> _buildRelated(Map<int, String> names) {
    final provider = relatedWordsProvider(_key(1));
    final first = ref.watch(provider);
    final counts = first.value?.counts;

    return [
      SliverPadding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        sliver: SliverToBoxAdapter(
          child: SegmentedPill(
            labels: [
              for (final match in WordMatch.values)
                counts == null
                    ? match.label
                    : '${match.label} (${counts[match]})',
            ],
            selected: _match.index,
            onSelected: (index) =>
                setState(() => _match = WordMatch.values[index]),
          ),
        ),
      ),
      switch (first) {
        AsyncValue(hasValue: true) => SliverPadding(
          padding: const EdgeInsets.only(top: 8, bottom: 32),
          sliver: SliverList.separated(
            key: ValueKey(_match),
            itemCount: counts![_match],
            separatorBuilder: (_, _) =>
                const Divider(height: 1, indent: 16, endIndent: 16),
            // Bagian berikutnya baru diminta setelah barisnya hampir terlihat.
            itemBuilder: (_, index) => _RelatedRow(
              provider: _key(index ~/ RelatedWords.perPage + 1),
              index: index % RelatedWords.perPage,
              surahNames: names,
              onTap: _open,
            ),
          ),
        ),
        AsyncValue(isLoading: true) => const SliverToBoxAdapter(
          child: Padding(
            padding: EdgeInsets.all(32),
            child: Center(child: CircularProgressIndicator()),
          ),
        ),
        AsyncValue(:final error) => SliverToBoxAdapter(
          child: QuranMessage(
            icon: AppIcons.cloudSlash,
            title: 'Daftar kata belum dapat dimuat',
            message: switch (error) {
              // Server lama belum punya alamat ini.
              ApiException(statusCode: 404) =>
                'Daftar kata seakar belum tersedia di server Salima.',
              ApiException(:final message) => message,
              _ => 'Terjadi kesalahan saat menyiapkan daftar kata.',
            },
            onRetry: () => ref.invalidate(provider),
          ),
        ),
      },
    ];
  }
}

class _RelatedRow extends ConsumerWidget {
  const _RelatedRow({
    required this.provider,
    required this.index,
    required this.surahNames,
    required this.onTap,
  });

  final RelatedWordsKey provider;

  /// Urutan di dalam bagiannya.
  final int index;
  final Map<int, String> surahNames;
  final ValueChanged<RelatedWord> onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final text = Theme.of(context).textTheme;
    final chunk = ref.watch(relatedWordsProvider(provider));
    final word = chunk.value?.words.elementAtOrNull(index);

    if (word == null) {
      // Tinggi tetap, supaya gulir cepat tidak meminta banyak bagian.
      return SizedBox(
        height: 72,
        child: index == 0 && chunk.hasError && !chunk.isLoading
            ? Center(
                child: TextButton.icon(
                  onPressed: () =>
                      ref.invalidate(relatedWordsProvider(provider)),
                  icon: const Icon(AppIcons.arrowClockwise),
                  label: const Text('Lanjutan gagal dimuat. Coba lagi'),
                ),
              )
            : null,
      );
    }

    final name = surahNames[word.surahNumber] ?? 'Surah';

    return InkWell(
      onTap: () => onTap(word),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 72),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${word.surahNumber}. $name ayat ${word.ayahNumber}',
                      style: text.titleSmall?.copyWith(
                        color: AppColors.forestGreen,
                      ),
                    ),
                    if (word.isMeaningHidden)
                      Text('Arti tidak ditampilkan', style: text.bodySmall)
                    else if (word.meaning case final meaning?)
                      Text(meaning, style: text.bodyMedium),
                  ],
                ),
              ),
              if (word.text case final arabic?) ...[
                const SizedBox(width: 12),
                UthmaniText(arabic, fontSize: 26, height: 1.7),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
