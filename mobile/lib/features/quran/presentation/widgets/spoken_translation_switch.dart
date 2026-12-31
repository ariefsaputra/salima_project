import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_icons.dart';
import '../providers/spoken_translation_provider.dart';

/// Pilihan membacakan terjemahan setelah setiap ayat, di pengaturan qari.
class SpokenTranslationSwitch extends ConsumerWidget {
  const SpokenTranslationSwitch({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final text = Theme.of(context).textTheme;

    return Card(
      clipBehavior: Clip.antiAlias,
      child: SwitchListTile(
        title: Text('Bacakan terjemahan', style: text.labelLarge),
        subtitle: Text(
          'Setiap ayat disusul terjemahan Indonesia dengan suara otomatis dari '
          'HP, bukan rekaman orang.',
          style: text.bodySmall,
        ),
        value: ref.watch(spokenTranslationProvider).value ?? false,
        onChanged: (enabled) => _select(context, ref, enabled),
      ),
    );
  }
}

/// Tombol yang sama di bar murottal.
class SpokenTranslationButton extends ConsumerWidget {
  const SpokenTranslationButton({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final enabled = ref.watch(spokenTranslationProvider).value ?? false;

    return IconButton(
      tooltip: enabled
          ? 'Berhenti membacakan terjemahan'
          : 'Bacakan terjemahan',
      isSelected: enabled,
      style: enabled
          ? IconButton.styleFrom(
              backgroundColor: AppColors.sage.withValues(alpha: 0.4),
            )
          : null,
      color: AppColors.forestGreen,
      icon: const Icon(AppIcons.translate),
      onPressed: () => _select(context, ref, !enabled),
    );
  }
}

Future<void> _select(BuildContext context, WidgetRef ref, bool enabled) async {
  final messenger = ScaffoldMessenger.of(context);
  final voice = ref.read(translationVoiceProvider);
  final selected = await ref
      .read(spokenTranslationProvider.notifier)
      .select(enabled);
  if (selected) return;

  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: const Text(
          'HP ini belum punya suara bahasa Indonesia. Pasang lewat pengaturan '
          'text-to-speech.',
        ),
        action: SnackBarAction(label: 'Buka', onPressed: voice.openSettings),
      ),
    );
}
