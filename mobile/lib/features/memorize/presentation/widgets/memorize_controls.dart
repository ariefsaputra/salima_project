import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_icons.dart';
import '../../../../core/theme/app_radius.dart';
import '../../../quran/presentation/providers/quran_provider.dart';
import '../../data/memorize_scope.dart';
import '../../data/memorize_settings.dart';
import '../memorize_audio_provider.dart';
import '../memorize_settings_provider.dart';

/// Pengulangan, putar atau jeda, dan selesai.
class MemorizeControls extends ConsumerWidget {
  const MemorizeControls({
    super.key,
    required this.phase,
    required this.repeats,
    required this.onPlay,
    required this.onFinish,
  });

  /// Null jika tidak ada ayat yang diperdengarkan.
  final MemorizeAudioPhase? phase;
  final int repeats;
  final VoidCallback onPlay;
  final VoidCallback onFinish;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isLoading = phase == MemorizeAudioPhase.loading;
    final (tooltip, icon) = switch (phase) {
      null => ('Perdengarkan ayat', AppIcons.playFill),
      MemorizeAudioPhase.loading => ('Menyiapkan audio', AppIcons.playFill),
      MemorizeAudioPhase.playing ||
      MemorizeAudioPhase.echo => ('Jeda', AppIcons.pauseFill),
      MemorizeAudioPhase.paused => ('Lanjutkan', AppIcons.playFill),
      MemorizeAudioPhase.failed => ('Coba lagi', AppIcons.arrowClockwise),
    };

    return Row(
      spacing: 12,
      children: [
        Expanded(
          child: MenuAnchor(
            menuChildren: [
              for (final choice in MemorizeSettings.repeatChoices)
                MenuItemButton(
                  trailingIcon: choice == repeats
                      ? const Icon(AppIcons.check, size: 18)
                      : null,
                  onPressed: () => ref
                      .read(memorizeSettingsProvider.notifier)
                      .change((current) => current.copyWith(repeats: choice)),
                  child: Text(MemorizeSettings.repeatLabel(choice)),
                ),
            ],
            builder: (context, menu, _) => _Pill(
              icon: AppIcons.repeat,
              label:
                  'Ulang ${MemorizeSettings.repeatLabel(repeats).toLowerCase()}',
              onPressed: () => menu.isOpen ? menu.close() : menu.open(),
            ),
          ),
        ),
        Stack(
          alignment: Alignment.center,
          children: [
            IconButton.filled(
              tooltip: tooltip,
              iconSize: 26,
              padding: const EdgeInsets.all(12),
              icon: Icon(icon, color: Colors.white),
              onPressed: isLoading ? null : onPlay,
            ),
            if (isLoading)
              const IgnorePointer(
                child: SizedBox.square(
                  dimension: 50,
                  child: CircularProgressIndicator(
                    strokeWidth: 3,
                    color: AppColors.softGold,
                  ),
                ),
              ),
          ],
        ),
        Expanded(
          child: _Pill(
            icon: AppIcons.check,
            label: 'Selesai',
            onPressed: onFinish,
          ),
        ),
      ],
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill({
    required this.icon,
    required this.label,
    required this.onPressed,
  });

  final IconData icon;
  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => FittedBox(
    fit: BoxFit.scaleDown,
    child: OutlinedButton.icon(
      style: OutlinedButton.styleFrom(
        foregroundColor: AppColors.forestGreen,
        side: const BorderSide(color: AppColors.sage),
        padding: const EdgeInsets.symmetric(horizontal: 16),
      ),
      onPressed: onPressed,
      icon: Icon(icon, size: 20),
      label: Text(label),
    ),
  );
}

/// Terjemahan ayat yang terakhir dibuka. Tingginya tetap, supaya susunan
/// halaman tidak bergeser saat ayat dibuka dan ditutup.
class OpenedTranslation extends ConsumerWidget {
  const OpenedTranslation({super.key, required this.verse});

  final Verse? verse;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final text = Theme.of(context).textTheme;
    final ayah = switch (verse) {
      final verse? => ref.watch(ayahProvider(verse)),
      null => null,
    };

    return Container(
      width: double.infinity,
      height: 72,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: AppColors.cream,
        borderRadius: BorderRadius.circular(AppRadius.md),
      ),
      child: SingleChildScrollView(
        key: ValueKey(verse),
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: switch (ayah) {
          null => Text(
            'Terjemahan ayat yang Anda buka tampil di sini.',
            style: text.bodySmall,
          ),
          AsyncData(value: final ayah) => Text(
            ayah == null || ayah.translation.isEmpty
                ? 'Terjemahan ayat ini belum tersedia.'
                : ayah.translation,
            style: text.bodyMedium,
          ),
          AsyncError() => Text(
            'Terjemahan belum dapat dimuat.',
            style: text.bodySmall,
          ),
          _ => Text('Memuat terjemahan…', style: text.bodySmall),
        },
      ),
    );
  }
}
