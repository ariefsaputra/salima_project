import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/date_labels.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_icons.dart';
import '../../../core/widgets/number_badge.dart';
import '../../memorize/data/memorize_scope.dart';
import '../../memorize/presentation/memorize_screen.dart';
import '../../quran/data/models/surah.dart';
import '../../quran/presentation/providers/quran_provider.dart';
import '../../quran/presentation/widgets/quran_message.dart';
import '../data/quran_progress.dart';
import '../data/tahfidz_progress.dart';
import 'quran_progress_provider.dart';
import 'tahfidz_target_form.dart';
import 'widgets/mark_sheet.dart';
import 'widgets/progress_parts.dart';

class TahfidzTab extends ConsumerWidget {
  const TahfidzTab({super.key, required this.progress});

  final QuranProgress progress;

  @override
  Widget build(BuildContext context, WidgetRef ref) => ref
      .watch(surahListProvider)
      .when(
        skipError: true,
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, _) => QuranMessage(
          icon: AppIcons.cloudSlash,
          title: 'Daftar surah belum dapat dimuat',
          message: 'Periksa koneksi internet, lalu coba lagi.',
          onRetry: () => ref.invalidate(surahListProvider),
        ),
        data: (surahs) => progress.tahfidzTarget == null
            ? TahfidzTargetForm(surahs: surahs)
            : _Content(progress: progress, surahs: surahs),
      );
}

class _Content extends ConsumerWidget {
  const _Content({required this.progress, required this.surahs});

  final QuranProgress progress;
  final List<Surah> surahs;

  static const _reviewsShown = 3;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final text = Theme.of(context).textTheme;
    final tahfidz = TahfidzProgress(
      progress,
      target: progress.tahfidzTarget!,
      surahs: surahs,
      today: ref.watch(clockProvider)(),
    );
    final portion = tahfidz.portion;

    final top = [
      ProgressHero(
        fraction: tahfidz.fraction,
        percent: tahfidz.percent,
        percentLabel: 'hafal',
        caption: 'Target hafalan: ${tahfidz.title}',
        count: tahfidz.memorizedCount,
        countLabel: 'dari ${tahfidz.totalVerses} ayat',
        details: [
          '${tahfidz.finishedSurahs} dari ${tahfidz.parts.length} surah '
              'sudah hafal',
          tahfidz.isDone
              ? 'Alhamdulillah, target ini selesai'
              : 'Perkiraan selesai ${dateLabel(tahfidz.finishesOn)}',
        ],
      ),
      const SizedBox(height: 12),
      ProgressSection(
        title: 'Hafalan baru hari ini',
        action: TextButton(
          onPressed: () => _changeTarget(context),
          child: const Text('Ubah target'),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 12,
          children: [
            DailyTargetBar(
              done: tahfidz.todayCount,
              daily: tahfidz.target.dailyVerses,
              unit: 'ayat',
            ),
            if (portion != null)
              ElevatedButton(
                onPressed: () => _memorize(
                  context,
                  MemorizeScope.verses(
                    portion.surah,
                    portion.first,
                    portion.last,
                  ),
                ),
                child: Text(
                  'Lanjut ${portion.surah.nameLatin} ayat ${portion.first}',
                ),
              ),
          ],
        ),
      ),
      if (tahfidz.hasMemorized) ...[
        const SizedBox(height: 12),
        ProgressSection(
          title: 'Waktunya murajaah',
          note: tahfidz.reviews.isEmpty ? null : 'Paling lama belum diulang',
          child: tahfidz.reviews.isEmpty
              ? Text(
                  'Semua hafalan sudah diulang hari ini.',
                  style: text.bodyMedium,
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (final item in tahfidz.reviews.take(_reviewsShown))
                      _ReviewRow(
                        item,
                        onOpen: () => _memorize(
                          context,
                          MemorizeScope.surah(item.surah),
                          level: MemorizeLevel.firstAyah,
                        ),
                        onDone: () => _review(context, ref, item.surah),
                      ),
                    if (tahfidz.reviews.length > _reviewsShown)
                      Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: Text(
                          '${tahfidz.reviews.length - _reviewsShown} surah '
                          'lain juga belum diulang hari ini.',
                          style: text.bodySmall,
                        ),
                      ),
                  ],
                ),
        ),
      ],
      Padding(
        padding: const EdgeInsets.fromLTRB(4, 20, 4, 4),
        child: Row(
          children: [
            Expanded(child: Text('Daftar surah', style: text.titleMedium)),
            Text('${tahfidz.parts.length} surah', style: text.bodySmall),
          ],
        ),
      ),
    ];

    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
      itemCount: top.length + tahfidz.parts.length,
      itemBuilder: (context, index) => index < top.length
          ? top[index]
          : _PartRow(
              tahfidz.parts[index - top.length],
              onTap: () =>
                  _openSurah(context, tahfidz.parts[index - top.length].surah),
            ),
    );
  }

  void _changeTarget(BuildContext context) => Navigator.push(
    context,
    MaterialPageRoute<void>(
      builder: (context) => Scaffold(
        appBar: AppBar(title: const Text('Target Tahfidz')),
        body: TahfidzTargetForm(
          surahs: surahs,
          current: progress.tahfidzTarget,
          onSaved: () => Navigator.pop(context),
        ),
      ),
    ),
  );

  void _memorize(
    BuildContext context,
    MemorizeScope scope, {
    MemorizeLevel level = MemorizeLevel.full,
  }) => Navigator.push(
    context,
    MaterialPageRoute<void>(
      builder: (_) => MemorizeVersesScreen(scope: scope, level: level),
    ),
  );

  void _openSurah(BuildContext context, Surah surah) => showMarkSheet(
    context,
    title: surah.nameLatin,
    hint: 'Ketuk ayat yang sudah Anda hafal. Ketuk lagi untuk membatalkan.',
    kind: MarkKind.tahfidz,
    group: surah.number,
    items: [for (var ayah = 1; ayah <= surah.numberOfAyahs; ayah++) ayah],
    unit: 'ayat hafal',
    whole: 'surah ini',
    openLabel: (_) => 'Hafalkan surah ini',
    onOpen: (_) => _memorize(context, MemorizeScope.surah(surah)),
  );

  void _review(BuildContext context, WidgetRef ref, Surah surah) {
    final notifier = ref.read(quranProgressProvider.notifier);
    final previous = progress.marksOf(MarkKind.murajaah, surah.number)[0];
    notifier.mark(MarkKind.murajaah, surah.number, [0]);

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text('${surah.nameLatin} sudah diulang hari ini.'),
          action: SnackBarAction(
            label: 'Urungkan',
            onPressed: () => notifier.mark(
              MarkKind.murajaah,
              surah.number,
              [0],
              isMarked: previous != null,
              date: previous,
            ),
          ),
        ),
      );
  }
}

class _ReviewRow extends StatelessWidget {
  const _ReviewRow(this.item, {required this.onOpen, required this.onDone});

  final ReviewItem item;
  final VoidCallback onOpen;
  final VoidCallback onDone;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final when = item.daysAgo == 1 ? 'kemarin' : '${item.daysAgo} hari lalu';

    return DecoratedBox(
      decoration: const BoxDecoration(
        border: Border(top: BorderSide(color: AppColors.border)),
      ),
      child: Row(
        children: [
          Expanded(
            child: InkWell(
              onTap: onOpen,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 2,
                  children: [
                    Text(item.surah.nameLatin, style: text.labelLarge),
                    Text(
                      item.wasReviewed
                          ? 'Terakhir diulang $when'
                          : 'Dihafal $when',
                      style: text.bodySmall,
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              foregroundColor: AppColors.forestGreen,
              side: const BorderSide(color: AppColors.sage),
              padding: const EdgeInsets.symmetric(horizontal: 14),
            ),
            onPressed: onDone,
            icon: const Icon(AppIcons.check, size: 16),
            label: Text(
              'Sudah',
              semanticsLabel: '${item.surah.nameLatin} sudah diulang',
            ),
          ),
        ],
      ),
    );
  }
}

class _PartRow extends StatelessWidget {
  const _PartRow(this.part, {required this.onTap});

  final SurahPart part;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final isWhole = part.length == part.surah.numberOfAyahs;
    final range = isWhole ? '' : 'Ayat ${part.firstAyah}–${part.lastAyah} · ';

    return InkWell(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 12),
        decoration: const BoxDecoration(
          border: Border(bottom: BorderSide(color: AppColors.border)),
        ),
        child: Row(
          children: [
            NumberBadge(part.surah.number),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 2,
                children: [
                  Text(
                    part.surah.nameLatin,
                    style: text.titleMedium?.copyWith(fontSize: 15),
                  ),
                  Text(
                    range +
                        (part.isDone
                            ? 'Hafal'
                            : part.memorizedCount > 0
                            ? '${part.memorizedCount} dari ${part.length} ayat '
                                  'hafal'
                            : '${part.length} ayat'),
                    style: text.bodySmall,
                  ),
                ],
              ),
            ),
            if (part.isDone)
              const Icon(AppIcons.checkCircleFill, color: AppColors.forestGreen)
            else
              const Icon(AppIcons.caretRight, size: 20),
          ],
        ),
      ),
    );
  }
}
