import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_icons.dart';
import '../providers/quran_audio_provider.dart';
import 'spoken_translation_switch.dart';

/// Kendali murottal di bawah layar. Tidak tampil jika tidak ada yang diputar.
class QuranAudioBar extends ConsumerWidget {
  const QuranAudioBar({super.key, this.atScreenBottom = true});

  /// False jika masih ada menu lain di bawahnya.
  final bool atScreenBottom;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final audio = ref.watch(quranAudioProvider);
    if (audio == null) return const SizedBox.shrink();

    final player = ref.read(quranAudioProvider.notifier);
    final text = Theme.of(context).textTheme;
    final ayah = audio.ayahNumber == QuranAudio.basmalah
        ? 'Basmalah'
        : audio.translator == null
        ? 'Ayat ${audio.ayahNumber}'
        : 'Terjemahan ayat ${audio.ayahNumber}';

    return Material(
      color: AppColors.surface,
      elevation: 8,
      shadowColor: AppColors.forestGreen.withValues(alpha: 0.3),
      child: SafeArea(
        top: false,
        bottom: atScreenBottom,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 6),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                '${audio.surah.nameLatin} · $ayah',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: text.labelLarge,
              ),
              Text(
                audio.error ??
                    (audio.translator != null
                        ? 'Suara otomatis · ${audio.translator}'
                        : audio.reciter.isEmpty
                        ? 'Menyiapkan audio…'
                        : audio.reciter),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: audio.error == null
                    ? text.bodySmall
                    : text.bodySmall?.copyWith(color: AppColors.error),
              ),
              const SizedBox(height: 4),
              IconTheme.merge(
                data: const IconThemeData(size: 24),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    IconButton(
                      tooltip: audio.repeatsAyah
                          ? 'Berhenti mengulang ayat'
                          : 'Ulangi ayat ini',
                      isSelected: audio.repeatsAyah,
                      style: audio.repeatsAyah
                          ? IconButton.styleFrom(
                              backgroundColor: AppColors.sage.withValues(
                                alpha: 0.4,
                              ),
                            )
                          : null,
                      color: AppColors.forestGreen,
                      icon: Icon(
                        audio.repeatsAyah
                            ? AppIcons.repeatOnce
                            : AppIcons.repeat,
                      ),
                      onPressed: player.toggleRepeat,
                    ),
                    const SpokenTranslationButton(),
                    IconButton(
                      tooltip: 'Ayat sebelumnya',
                      color: AppColors.forestGreen,
                      icon: const Icon(AppIcons.skipBackFill),
                      onPressed: player.hasPrevious ? player.previous : null,
                    ),
                    _PlayButton(audio: audio, onPressed: player.toggle),
                    IconButton(
                      tooltip: 'Ayat berikutnya',
                      color: AppColors.forestGreen,
                      icon: const Icon(AppIcons.skipForwardFill),
                      onPressed: player.hasNext ? player.next : null,
                    ),
                    IconButton(
                      tooltip: 'Tutup murottal',
                      color: AppColors.forestGreen,
                      icon: const Icon(AppIcons.x),
                      onPressed: player.close,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PlayButton extends StatelessWidget {
  const _PlayButton({required this.audio, required this.onPressed});

  final QuranAudio audio;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final isLoading = audio.phase == QuranAudioPhase.loading;
    final (tooltip, icon) = switch (audio.phase) {
      QuranAudioPhase.loading => ('Menyiapkan audio', AppIcons.playFill),
      QuranAudioPhase.playing => ('Jeda', AppIcons.pauseFill),
      QuranAudioPhase.paused => ('Lanjutkan', AppIcons.playFill),
      QuranAudioPhase.failed => ('Coba lagi', AppIcons.arrowClockwise),
    };

    return Stack(
      alignment: Alignment.center,
      children: [
        IconButton.filled(
          tooltip: tooltip,
          iconSize: 26,
          padding: const EdgeInsets.all(13),
          icon: Icon(icon, color: Colors.white),
          onPressed: isLoading ? null : onPressed,
        ),
        if (isLoading ||
            (audio.isBuffering && audio.phase == QuranAudioPhase.playing))
          const IgnorePointer(
            child: SizedBox.square(
              dimension: 52,
              child: CircularProgressIndicator(
                strokeWidth: 3,
                color: AppColors.softGold,
              ),
            ),
          ),
      ],
    );
  }
}
