import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_icons.dart';
import '../../../core/theme/app_radius.dart';
import '../../../core/widgets/mosque_scene.dart';
import '../../quran/data/models/surah.dart';
import '../../quran/data/models/tafsir.dart';
import '../../quran/presentation/providers/quran_provider.dart';
import '../../quran/presentation/widgets/bookmark_button.dart';
import 'tafsir_provider.dart';
import 'widgets/tafsir_text.dart';

/// Tafsir lengkap satu ayat beserta rujukannya.
class TafsirReadingScreen extends ConsumerWidget {
  const TafsirReadingScreen({
    super.key,
    required this.surah,
    required this.ayahNumber,
    required this.tafsir,
  });

  final Surah surah;
  final int ayahNumber;
  final Tafsir tafsir;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final text = Theme.of(context).textTheme;
    final scale = ref.watch(tafsirTextScaleProvider).value ?? 1;
    final blocks = tafsir.blocks;

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                tafsir.kitab.name,
                style: const TextStyle(fontSize: 18),
              ),
            ),
            Text(
              '${surah.nameLatin} · Ayat $ayahNumber',
              style: text.bodySmall,
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Ukuran teks',
            icon: const Icon(AppIcons.textAa),
            onPressed: () => showModalBottomSheet<void>(
              context: context,
              showDragHandle: true,
              builder: (_) => const _TextSizeSheet(),
            ),
          ),
          BookmarkButton(
            surahNumber: surah.number,
            ayahNumber: ayahNumber,
            pageNumber: ref
                .watch(ayahProvider((surah.number, ayahNumber)))
                .value
                ?.pageNumber,
          ),
          const SizedBox(width: 4),
        ],
      ),
      // Dibangun per bagian: satu tafsir bisa sepanjang puluhan layar.
      body: CustomScrollView(
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            sliver: SliverList.list(
              children: [
                _Banner(tafsir.kitab),
                const SizedBox(height: 20),
                const _SectionTitle(AppIcons.bookOpen, 'Tafsir Ayat'),
                if (tafsir.coversManyAyahs)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(
                      '${tafsir.ayahLabel} dibahas bersama di kitab ini.',
                      style: text.bodySmall,
                    ),
                  ),
                const SizedBox(height: 12),
              ],
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            sliver: SliverList.separated(
              itemCount: blocks.length,
              separatorBuilder: (_, _) => const SizedBox(height: 14),
              itemBuilder: (_, index) =>
                  _Scaled(scale, child: TafsirBlockView(blocks[index])),
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 24, 16, 40),
            sliver: SliverList.list(
              children: [
                if (tafsir.footnotes.isNotEmpty) ...[
                  const Divider(),
                  const SizedBox(height: 12),
                  _Scaled(
                    scale,
                    child: Text(tafsir.footnotes, style: text.bodySmall),
                  ),
                  const SizedBox(height: 16),
                ],
                const Divider(),
                const SizedBox(height: 12),
                const _SectionTitle(AppIcons.stack, 'Rujukan'),
                const SizedBox(height: 8),
                Text(
                  [
                    '${tafsir.kitab.name}, ${tafsir.kitab.author}.',
                    'QS. ${surah.nameLatin} · ${tafsir.ayahLabel}.',
                    'Sumber: ${tafsir.kitab.source}'
                        '${tafsir.version.isEmpty ? '' : ', versi ${tafsir.version}'}.',
                  ].join('\n'),
                  style: text.bodyMedium,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Memperbesar teks di atas ukuran teks yang dipilih di sistem.
class _Scaled extends StatelessWidget {
  const _Scaled(this.scale, {required this.child});

  final double scale;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final system = MediaQuery.textScalerOf(context).scale(16) / 16;

    return MediaQuery(
      data: MediaQuery.of(
        context,
      ).copyWith(textScaler: TextScaler.linear(system * scale)),
      child: child,
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.icon, this.title);

  final IconData icon;
  final String title;

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.primary;

    return Row(
      children: [
        Icon(icon, color: color),
        const SizedBox(width: 10),
        Text(
          title,
          style: Theme.of(
            context,
          ).textTheme.titleLarge?.copyWith(fontSize: 18, color: color),
        ),
      ],
    );
  }
}

class _Banner extends StatelessWidget {
  const _Banner(this.kitab);

  final TafsirKitab kitab;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;

    return ClipRRect(
      borderRadius: BorderRadius.circular(AppRadius.lg),
      child: ColoredBox(
        color: AppColors.sage.withValues(alpha: 0.35),
        child: Stack(
          children: [
            const Positioned.fill(
              child: Opacity(
                opacity: 0.35,
                child: MosqueScene(alignment: 0.86, scale: 0.9),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 20, 110, 20),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppColors.forestGreen,
                      borderRadius: BorderRadius.circular(AppRadius.lg),
                    ),
                    child: const Icon(
                      AppIcons.bookOpenText,
                      color: AppColors.softGold,
                      size: 30,
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(kitab.name, style: text.titleMedium),
                        const SizedBox(height: 4),
                        Text(
                          kitab.author,
                          style: text.bodySmall?.copyWith(
                            color: AppColors.textPrimary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TextSizeSheet extends ConsumerWidget {
  const _TextSizeSheet();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scale = ref.watch(tafsirTextScaleProvider).value ?? 1;
    final notifier = ref.read(tafsirTextScaleProvider.notifier);

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Ukuran teks', style: Theme.of(context).textTheme.titleMedium),
            Row(
              children: [
                const Icon(AppIcons.textT, size: 16),
                Expanded(
                  child: Slider(
                    value: scale,
                    min: TafsirTextScaleNotifier.min,
                    max: TafsirTextScaleNotifier.max,
                    divisions: 10,
                    label: '${(scale * 100).round()}%',
                    onChanged: notifier.preview,
                    onChangeEnd: notifier.save,
                  ),
                ),
                const Icon(AppIcons.textT, size: 28),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
