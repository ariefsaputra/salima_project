import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radius.dart';
import '../../../progress/data/quran_progress.dart';
import '../../../progress/presentation/quran_progress_provider.dart';
import '../../../quran/data/models/surah.dart';
import '../../../quran/presentation/providers/quran_provider.dart';
import '../../data/memorize_scope.dart';

/// Pilihan pengguna di lembar "Selesai". Null jika lembarnya hanya ditutup.
sealed class MemorizeResult {
  const MemorizeResult();
}

class MemorizeSaved extends MemorizeResult {
  const MemorizeSaved(this.message);

  final String message;
}

class MemorizeRepeat extends MemorizeResult {
  const MemorizeRepeat(this.from);

  final Verse from;
}

/// Pengguna sendiri yang menentukan ayat mana yang sudah hafal.
Future<MemorizeResult?> showMemorizeFinish(
  BuildContext context, {
  required List<Verse> verses,
  required Set<Verse> helped,

  /// Ayat yang tidak sempat dibuka langsung terpilih.
  required bool preselects,

  /// Surah yang bisa dicatat sudah diulang.
  required Surah? reviewable,
}) => showModalBottomSheet<MemorizeResult>(
  context: context,
  backgroundColor: AppColors.warmIvory,
  showDragHandle: true,
  isScrollControlled: true,
  useSafeArea: true,
  builder: (_) => _FinishSheet(
    verses: verses,
    helped: {...helped},
    preselects: preselects,
    reviewable: reviewable,
  ),
);

class _FinishSheet extends ConsumerStatefulWidget {
  const _FinishSheet({
    required this.verses,
    required this.helped,
    required this.preselects,
    required this.reviewable,
  });

  final List<Verse> verses;
  final Set<Verse> helped;
  final bool preselects;
  final Surah? reviewable;

  @override
  ConsumerState<_FinishSheet> createState() => _FinishSheetState();
}

class _FinishSheetState extends ConsumerState<_FinishSheet> {
  late final _selected = <Verse>{
    if (widget.preselects)
      for (final verse in widget.verses)
        if (!widget.helped.contains(verse)) verse,
  };

  Future<void> _save(Set<Verse> verses) async {
    final notifier = ref.read(quranProgressProvider.notifier);
    for (final surah in {for (final verse in verses) verse.$1}) {
      await notifier.mark(MarkKind.tahfidz, surah, [
        for (final verse in verses)
          if (verse.$1 == surah) verse.$2,
      ]);
    }
    if (!mounted) return;
    Navigator.pop(
      context,
      MemorizeSaved('${verses.length} ayat ditandai hafal.'),
    );
  }

  Future<void> _review(Surah surah) async {
    await ref.read(quranProgressProvider.notifier).mark(
      MarkKind.murajaah,
      surah.number,
      [0],
    );
    if (!mounted) return;
    Navigator.pop(
      context,
      MemorizeSaved('${surah.nameLatin} sudah diulang hari ini.'),
    );
  }

  static String _ayahs(List<Verse> verses) =>
      verses.length == 1 ? 'ayat ${verses.first.$2}' : '${verses.length} ayat';

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final progress = ref.watch(quranProgressProvider).value;
    final surahs = ref.watch(surahListProvider).value ?? const <Surah>[];

    final groups = <int, List<Verse>>{};
    for (final verse in widget.verses) {
      (groups[verse.$1] ??= []).add(verse);
    }
    final memorized = {
      for (final verse in widget.verses)
        if (progress
                ?.marksOf(MarkKind.tahfidz, verse.$1)
                .containsKey(verse.$2) ??
            false)
          verse,
    };
    final open = [
      for (final verse in widget.verses)
        if (!memorized.contains(verse)) verse,
    ];
    final selected = [
      for (final verse in open)
        if (_selected.contains(verse)) verse,
    ];
    final helped = [
      for (final verse in widget.verses)
        if (widget.helped.contains(verse)) verse,
    ];
    final reviewable = switch (widget.reviewable) {
      final surah?
          when progress?.marksOf(MarkKind.tahfidz, surah.number).isNotEmpty ??
              false =>
        surah,
      _ => null,
    };

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Flexible(
              child: CustomScrollView(
                shrinkWrap: true,
                slivers: [
                  SliverToBoxAdapter(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      spacing: 6,
                      children: [
                        Text(
                          open.isEmpty
                              ? 'Semua ayat ini sudah hafal'
                              : 'Ayat mana yang sudah hafal?',
                          style: text.titleLarge,
                        ),
                        Text(
                          helped.isEmpty
                              ? 'Ketuk ayat yang sudah lancar tanpa melihat.'
                              : '${helped.length == 1 ? 'Ayat ${helped.first.$2}' : '${helped.length} ayat'} '
                                    'tadi sempat dibuka, jadi sebaiknya '
                                    'diulang dulu.',
                          style: text.bodySmall?.copyWith(height: 1.5),
                        ),
                        if (open.length > 1)
                          TextButton(
                            style: TextButton.styleFrom(
                              padding: EdgeInsets.zero,
                            ),
                            onPressed: () => setState(
                              () => selected.length == open.length
                                  ? _selected.clear()
                                  : _selected.addAll(open),
                            ),
                            child: Text(
                              selected.length == open.length
                                  ? 'Batalkan semua'
                                  : 'Pilih semua',
                            ),
                          )
                        else
                          const SizedBox(height: 8),
                      ],
                    ),
                  ),
                  for (final MapEntry(key: number, value: verses)
                      in groups.entries) ...[
                    if (groups.length > 1)
                      SliverToBoxAdapter(
                        child: Padding(
                          padding: const EdgeInsets.only(top: 4, bottom: 8),
                          child: Text(
                            surahs
                                    .where((surah) => surah.number == number)
                                    .firstOrNull
                                    ?.nameLatin ??
                                'Surah $number',
                            style: text.labelLarge,
                          ),
                        ),
                      ),
                    SliverGrid.builder(
                      itemCount: verses.length,
                      gridDelegate:
                          const SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: 5,
                            mainAxisSpacing: 8,
                            crossAxisSpacing: 8,
                            mainAxisExtent: 46,
                          ),
                      itemBuilder: (_, index) {
                        final verse = verses[index];
                        final isMemorized = memorized.contains(verse);
                        return _AyahCell(
                          number: verse.$2,
                          isMemorized: isMemorized,
                          isSelected: _selected.contains(verse),
                          wasHelped: widget.helped.contains(verse),
                          onTap: isMemorized
                              ? null
                              : () => setState(
                                  () => _selected.remove(verse)
                                      ? null
                                      : _selected.add(verse),
                                ),
                        );
                      },
                    ),
                    const SliverToBoxAdapter(child: SizedBox(height: 8)),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 4),
            Wrap(
              spacing: 14,
              runSpacing: 4,
              children: [
                if (memorized.isNotEmpty)
                  const _Legend('Hafal', _AyahCell.memorizedColor),
                if (selected.isNotEmpty)
                  const _Legend(
                    'Dipilih sekarang',
                    _AyahCell.selectedColor,
                    border: AppColors.forestGreen,
                  ),
                if (helped.isNotEmpty)
                  const _Legend(
                    'Sempat dibuka',
                    _AyahCell.helpedColor,
                    border: AppColors.warning,
                  ),
              ],
            ),
            const SizedBox(height: 14),
            if (open.isNotEmpty && (selected.isNotEmpty || reviewable == null))
              ElevatedButton(
                onPressed: selected.isEmpty
                    ? null
                    : () => _save(selected.toSet()),
                child: Text(
                  selected.isEmpty
                      ? 'Pilih ayat yang sudah hafal'
                      : 'Tandai ${_ayahs(selected)} hafal',
                ),
              )
            else if (reviewable != null)
              ElevatedButton(
                onPressed: () => _review(reviewable),
                child: const Text('Catat sudah murajaah'),
              ),
            const SizedBox(height: 10),
            OutlinedButton(
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.forestGreen,
                minimumSize: const Size(double.infinity, 52),
                side: const BorderSide(color: AppColors.sage),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(AppRadius.md),
                ),
              ),
              onPressed: () => Navigator.pop(
                context,
                helped.isEmpty ? null : MemorizeRepeat(helped.first),
              ),
              child: Text(
                helped.isEmpty
                    ? 'Lanjut berlatih'
                    : 'Ulangi dari ayat ${helped.first.$2}',
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AyahCell extends StatelessWidget {
  const _AyahCell({
    required this.number,
    required this.isMemorized,
    required this.isSelected,
    required this.wasHelped,
    required this.onTap,
  });

  static const memorizedColor = AppColors.forestGreen;
  static const selectedColor = Color(0xFFDFE9DD);
  static const helpedColor = Color(0xFFF6E9C6);

  final int number;
  final bool isMemorized;
  final bool isSelected;
  final bool wasHelped;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(10),
      side: isSelected || isMemorized
          ? const BorderSide(color: AppColors.forestGreen, width: 2)
          : BorderSide(color: wasHelped ? AppColors.warning : AppColors.border),
    );

    return Semantics(
      checked: isMemorized || isSelected,
      enabled: onTap != null,
      hint: wasHelped ? 'Sempat dibuka' : null,
      child: Material(
        color: isMemorized
            ? memorizedColor
            : wasHelped
            ? helpedColor
            : isSelected
            ? selectedColor
            : AppColors.surface,
        shape: shape,
        child: InkWell(
          customBorder: shape,
          onTap: onTap,
          child: Center(
            child: Text(
              '$number',
              textScaler: MediaQuery.textScalerOf(
                context,
              ).clamp(maxScaleFactor: 1.3),
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: isMemorized ? Colors.white : AppColors.textPrimary,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Legend extends StatelessWidget {
  const _Legend(this.label, this.color, {this.border});

  final String label;
  final Color color;
  final Color? border;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    spacing: 6,
    children: [
      Container(
        width: 13,
        height: 13,
        decoration: BoxDecoration(
          color: color,
          border: Border.all(color: border ?? color),
          borderRadius: BorderRadius.circular(4),
        ),
      ),
      Text(label, style: Theme.of(context).textTheme.bodySmall),
    ],
  );
}
