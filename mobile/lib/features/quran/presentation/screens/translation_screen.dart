import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_icons.dart';
import '../../data/models/indonesian_translation.dart';
import '../providers/translation_provider.dart';

/// Pilihan terjemahan Indonesia untuk bacaan dan pencarian.
class TranslationScreen extends ConsumerWidget {
  const TranslationScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final text = Theme.of(context).textTheme;
    final selected = ref.watch(selectedTranslationProvider).value;

    return Scaffold(
      appBar: AppBar(title: const Text('Terjemahan')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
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
            'Quran Foundation, dan catatan kakinya tidak ditampilkan.',
            style: text.bodySmall,
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}
