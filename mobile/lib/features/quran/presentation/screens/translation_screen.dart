import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_icons.dart';
import '../../../../core/widgets/segmented_pill.dart';
import '../../data/models/indonesian_translation.dart';
import '../../data/models/translation_view.dart';
import '../providers/translation_provider.dart';

/// Pilihan terjemahan Indonesia, dan cara menampilkannya di bacaan surah.
class TranslationScreen extends ConsumerWidget {
  const TranslationScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final text = Theme.of(context).textTheme;
    final selected = ref.watch(selectedTranslationProvider).value;
    final view =
        ref.watch(translationViewProvider).value ?? TranslationView.perAyah;

    return Scaffold(
      appBar: AppBar(title: const Text('Terjemahan')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          Text('Tampilan di bacaan surah', style: text.titleMedium),
          const SizedBox(height: 8),
          SegmentedPill(
            labels: [for (final view in TranslationView.values) view.label],
            selected: view.index,
            onSelected: (index) => ref
                .read(translationViewProvider.notifier)
                .select(TranslationView.values[index]),
          ),
          const SizedBox(height: 8),
          Text(switch (view) {
            TranslationView.perAyah =>
              'Terjemahan satu ayat penuh di bawah teks Arabnya.',
            TranslationView.perWord =>
              'Arti di bawah setiap kata Arab. Arti per kata berasal dari Quran '
                  'Foundation, bukan dari terjemahan yang dipilih di bawah, dan '
                  'nama penerjemahnya tidak disebutkan.',
          }, style: text.bodySmall),
          const SizedBox(height: 24),
          Text('Terjemahan ayat', style: text.titleMedium),
          const SizedBox(height: 8),
          Card(
            clipBehavior: Clip.antiAlias,
            child: Column(
              children: [
                for (final (index, translation)
                    in IndonesianTranslation.values.indexed) ...[
                  if (index > 0) const Divider(height: 1),
                  ListTile(
                    title: Text(translation.label, style: text.labelLarge),
                    subtitle: translation == IndonesianTranslation.standard
                        ? Text('Bawaan Salima', style: text.bodySmall)
                        : null,
                    selected: translation == selected,
                    trailing: Icon(
                      translation == selected
                          ? AppIcons.checkCircleFill
                          : AppIcons.circle,
                      color: translation == selected
                          ? AppColors.forestGreen
                          : AppColors.sage,
                    ),
                    onTap: () => ref
                        .read(selectedTranslationProvider.notifier)
                        .select(translation),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 16),
          Text(
            'Dipakai di semua bacaan dan pencarian. Terjemahan disediakan oleh '
            'Quran Foundation, dan catatan kakinya tidak ditampilkan. '
            'Di King Fahad, sebagian ayat sifat Allah diganti atau diberi '
            'catatan supaya sesuai lafaznya; sumbernya tertulis di bawah ayat.',
            style: text.bodySmall,
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}
