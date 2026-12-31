import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/network/api_exception.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_icons.dart';
import '../providers/reciter_provider.dart';
import '../widgets/quran_audio_bar.dart';
import '../widgets/quran_message.dart';
import '../widgets/spoken_translation_switch.dart';

/// Pilihan qari untuk semua murottal.
class ReciterScreen extends ConsumerWidget {
  const ReciterScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final text = Theme.of(context).textTheme;
    final selected = ref.watch(selectedReciterProvider).value?.id;

    return Scaffold(
      appBar: AppBar(title: const Text('Qari Murottal')),
      bottomNavigationBar: const QuranAudioBar(),
      body: ref
          .watch(recitersProvider)
          .when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (error, _) => QuranMessage(
              icon: AppIcons.cloudSlash,
              title: 'Daftar qari belum dapat dimuat',
              message: error is ApiException
                  ? error.message
                  : 'Terjadi kesalahan saat menyiapkan daftar qari.',
              onRetry: () => ref.invalidate(recitersProvider),
            ),
            data: (reciters) => ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
              children: [
                const SpokenTranslationSwitch(),
                const SizedBox(height: 16),
                Card(
                  clipBehavior: Clip.antiAlias,
                  child: Column(
                    children: [
                      for (final (index, reciter) in reciters.indexed) ...[
                        if (index > 0) const Divider(height: 1),
                        ListTile(
                          title: Text(reciter.name, style: text.labelLarge),
                          subtitle: reciter.style == null
                              ? null
                              : Text(reciter.style!, style: text.bodySmall),
                          selected: reciter.id == selected,
                          trailing: Icon(
                            reciter.id == selected
                                ? AppIcons.checkCircleFill
                                : AppIcons.circle,
                            color: reciter.id == selected
                                ? AppColors.forestGreen
                                : AppColors.sage,
                          ),
                          onTap: () => ref
                              .read(selectedReciterProvider.notifier)
                              .select(reciter),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  'Murottal diputar lewat internet, kecuali surah yang sudah '
                  'Anda unduh. Audio disediakan oleh Quran Foundation.',
                  style: text.bodySmall,
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
    );
  }
}
