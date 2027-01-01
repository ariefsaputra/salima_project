import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/date_labels.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_icons.dart';
import '../../../core/theme/app_radius.dart';
import '../../../core/widgets/duotone_icon.dart';
import '../../quran/presentation/providers/last_read_provider.dart';
import '../../quran/presentation/screens/quran_reader_screen.dart';
import '../data/khatam_progress.dart';
import '../data/quran_progress.dart';
import 'khatam_target_form.dart';
import 'quran_progress_provider.dart';
import 'widgets/mark_sheet.dart';
import 'widgets/progress_parts.dart';
import 'widgets/week_chart.dart';

class KhatamTab extends ConsumerWidget {
  const KhatamTab({super.key, required this.progress});

  final QuranProgress progress;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (progress.khatamTarget == null) {
      return const KhatamTargetForm(isFirst: true);
    }

    final khatam = KhatamProgress(progress, today: ref.watch(clockProvider)());
    final text = Theme.of(context).textTheme;
    final next = khatam.nextPage(ref.watch(lastReadProvider).value?.pageNumber);
    final weekTotal = khatam.week.fold(0, (sum, day) => sum + day.count);
    final weekDays = khatam.week.where((day) => day.count > 0).length;
    final finished = khatam.history
        .where((record) => record.finishedOn != null)
        .lastOrNull;

    void openMushaf(int page) => Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => QuranReaderScreen(initialPage: page)),
    );
    final changeTarget = TextButton(
      onPressed: () => Navigator.push(
        context,
        MaterialPageRoute<void>(
          builder: (context) => Scaffold(
            appBar: AppBar(title: const Text('Target Khatam')),
            body: KhatamTargetForm(
              isFirst: false,
              current: khatam.dailyPages,
              onSaved: () => Navigator.pop(context),
            ),
          ),
        ),
      ),
      child: Text(khatam.dailyPages == null ? 'Pasang target' : 'Ubah'),
    );

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
      children: [
        ProgressHero(
          fraction: khatam.fraction,
          percent: khatam.percent,
          percentLabel: 'khatam',
          caption: 'Khatam ${_ordinal(khatam.number)}',
          count: khatam.readCount,
          countLabel: 'dari ${KhatamProgress.totalPages} halaman',
          details: [
            'Lanjut di juz ${KhatamProgress.juzOfPage(next)}',
            if (khatam.finishesOn case final date?)
              'Perkiraan khatam ${dateLabel(date)}',
          ],
          action: FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.cream,
              foregroundColor: AppColors.forestGreen,
              minimumSize: const Size(double.infinity, 48),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(AppRadius.md),
              ),
            ),
            onPressed: () => openMushaf(next),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              spacing: 8,
              children: [
                Flexible(
                  child: Text(
                    khatam.readCount == 0
                        ? 'Mulai baca, halaman $next'
                        : 'Lanjut baca, halaman $next',
                  ),
                ),
                const Icon(AppIcons.arrowRight, size: 20),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        if (khatam.readCount == 0 && finished != null) ...[
          ProgressSection(
            title: 'Alhamdulillah, khatam ${_ordinal(finished.number)} selesai',
            child: Text(
              'Selesai pada ${_date(finished.finishedOn!)}. Halaman yang Anda '
              'baca berikutnya dihitung untuk khatam '
              '${_ordinal(khatam.number)}.',
              style: text.bodyMedium,
            ),
          ),
          const SizedBox(height: 12),
        ],
        ProgressSection(
          title: khatam.dailyPages == null ? 'Hari ini' : 'Target hari ini',
          action: changeTarget,
          child: switch (khatam.dailyPages) {
            final daily? => DailyTargetBar(
              done: khatam.todayCount,
              daily: daily,
              unit: 'halaman',
            ),
            null => CountText(count: khatam.todayCount, label: 'halaman'),
          },
        ),
        const SizedBox(height: 12),
        ProgressSection(
          title: '7 hari terakhir',
          note: weekTotal == 0
              ? 'Belum ada bacaan'
              : '$weekTotal halaman, $weekDays hari mengaji',
          child: WeekChart(week: khatam.week, target: khatam.dailyPages),
        ),
        const SizedBox(height: 12),
        ProgressSection(
          title: 'Peta 30 juz',
          note: '${khatam.finishedJuz} juz selesai',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 12,
            children: [
              GridView.builder(
                shrinkWrap: true,
                primary: false,
                itemCount: 30,
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 6,
                  mainAxisSpacing: 8,
                  crossAxisSpacing: 8,
                  mainAxisExtent: 46,
                ),
                itemBuilder: (context, index) {
                  final pages = KhatamProgress.pagesOfJuz(index + 1);
                  return _JuzCell(
                    juz: index + 1,
                    read: khatam.readIn(pages),
                    total: pages.length,
                    onTap: () => _openJuz(
                      context,
                      index + 1,
                      pages,
                      khatam.number,
                      openMushaf,
                    ),
                  );
                },
              ),
              Text(
                'Ketuk juz untuk melihat dan mengubah halamannya.',
                style: text.bodySmall,
              ),
            ],
          ),
        ),
        if (khatam.history.isNotEmpty) ...[
          const SizedBox(height: 12),
          ProgressSection(
            title: 'Riwayat khatam',
            child: Column(
              spacing: 12,
              children: [
                for (final record in khatam.history.reversed)
                  _HistoryRow(record),
              ],
            ),
          ),
        ],
      ],
    );
  }

  void _openJuz(
    BuildContext context,
    int juz,
    List<int> pages,
    int number,
    void Function(int page) openMushaf,
  ) {
    int first(Set<int> read) => pages.firstWhere(
      (page) => !read.contains(page),
      orElse: () => pages.first,
    );

    showMarkSheet(
      context,
      title: 'Juz $juz',
      hint:
          'Ketuk halaman untuk menandai atau membatalkan. Cocok juga untuk '
          'bacaan dari mushaf cetak.',
      kind: MarkKind.khatam,
      group: number,
      items: pages,
      unit: 'halaman',
      whole: 'juz $juz',
      openLabel: (read) => 'Buka mushaf di halaman ${first(read)}',
      onOpen: (read) => openMushaf(first(read)),
    );
  }
}

const _ordinals = [
  'pertama', 'kedua', 'ketiga', 'keempat', 'kelima', //
  'keenam', 'ketujuh', 'kedelapan', 'kesembilan', 'kesepuluh',
];

String _ordinal(int number) =>
    number <= _ordinals.length ? _ordinals[number - 1] : 'ke-$number';

String _date(String key) => dateLabel(DateTime.parse(key));

class _JuzCell extends StatelessWidget {
  const _JuzCell({
    required this.juz,
    required this.read,
    required this.total,
    required this.onTap,
  });

  final int juz;
  final int read;
  final int total;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isDone = read == total;
    final isStarted = read > 0 && !isDone;
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(10),
      side: isStarted
          ? const BorderSide(color: AppColors.forestGreen, width: 1.5)
          : BorderSide.none,
    );

    return Semantics(
      button: true,
      label: 'Juz $juz, $read dari $total halaman',
      excludeSemantics: true,
      onTap: onTap,
      child: Material(
        color: isDone
            ? AppColors.forestGreen
            : isStarted
            ? const Color(0xFFE1EAE0)
            : const Color(0xFFF1EFE7),
        shape: shape,
        child: InkWell(
          customBorder: shape,
          onTap: onTap,
          child: MediaQuery.withNoTextScaling(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              spacing: isStarted ? 4 : 0,
              children: [
                Text(
                  '$juz',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    height: 1.2,
                    color: isDone
                        ? Colors.white
                        : isStarted
                        ? AppColors.forestGreen
                        : AppColors.textSecondary,
                  ),
                ),
                if (isDone)
                  const Icon(
                    AppIcons.check,
                    size: 13,
                    color: AppColors.softGold,
                  ),
                if (isStarted)
                  SizedBox(
                    width: 30,
                    child: LinearProgressIndicator(
                      value: read / total,
                      minHeight: 4,
                      borderRadius: BorderRadius.circular(4),
                      color: AppColors.forestGreen,
                      backgroundColor: Colors.white,
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _HistoryRow extends StatelessWidget {
  const _HistoryRow(this.record);

  final KhatamRecord record;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final finished = record.finishedOn;

    return Row(
      children: [
        DuotoneIcon(
          finished == null ? AppIcons.quran : AppIcons.flag,
          size: 26,
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 2,
            children: [
              Text('Khatam ${_ordinal(record.number)}', style: text.labelLarge),
              Text(
                finished == null
                    ? 'Dimulai ${_date(record.startedOn)}, sedang berjalan'
                    : '${_date(record.startedOn)} sampai ${_date(finished)}',
                style: text.bodySmall,
              ),
            ],
          ),
        ),
      ],
    );
  }
}
