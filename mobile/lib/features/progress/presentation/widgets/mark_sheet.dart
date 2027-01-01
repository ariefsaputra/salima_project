import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radius.dart';
import '../../data/quran_progress.dart';
import '../quran_progress_provider.dart';

/// Lembar untuk menandai halaman atau ayat satu per satu.
Future<void> showMarkSheet(
  BuildContext context, {
  required String title,
  required String hint,
  required MarkKind kind,
  required int group,
  required List<int> items,

  /// Misalnya "halaman" atau "ayat hafal".
  required String unit,

  /// Misalnya "juz 10" atau "surah ini".
  required String whole,
  required String Function(Set<int> marked) openLabel,
  required void Function(Set<int> marked) onOpen,
}) => showModalBottomSheet<void>(
  context: context,
  backgroundColor: AppColors.warmIvory,
  showDragHandle: true,
  isScrollControlled: true,
  useSafeArea: true,
  builder: (sheet) => Consumer(
    builder: (context, ref, _) {
      final text = Theme.of(context).textTheme;
      final marks =
          ref.watch(quranProgressProvider).value?.marksOf(kind, group) ??
          const {};
      final marked = items.where(marks.containsKey).toSet();
      final isAll = marked.length == items.length;

      void mark(Iterable<int> items, {required bool isMarked}) => ref
          .read(quranProgressProvider.notifier)
          .mark(kind, group, items, isMarked: isMarked);

      return SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Flexible(
                // Keterangan ikut bergeser, supaya tombol tetap terlihat saat
                // ayatnya banyak atau hurufnya besar.
                child: CustomScrollView(
                  shrinkWrap: true,
                  slivers: [
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.only(bottom: 14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          spacing: 6,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(title, style: text.titleLarge),
                                ),
                                Expanded(
                                  child: Text(
                                    '${marked.length} dari ${items.length} '
                                    '$unit',
                                    textAlign: TextAlign.end,
                                    style: text.bodySmall,
                                  ),
                                ),
                              ],
                            ),
                            Text(
                              hint,
                              style: text.bodySmall?.copyWith(height: 1.5),
                            ),
                          ],
                        ),
                      ),
                    ),
                    SliverGrid.builder(
                      itemCount: items.length,
                      gridDelegate:
                          const SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: 5,
                            mainAxisSpacing: 8,
                            crossAxisSpacing: 8,
                            mainAxisExtent: 46,
                          ),
                      itemBuilder: (_, index) => _MarkCell(
                        number: items[index],
                        isMarked: marked.contains(items[index]),
                        onTap: () => mark([
                          items[index],
                        ], isMarked: !marked.contains(items[index])),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              if (isAll)
                OutlinedButton(
                  style: _outlined,
                  onPressed: () => mark(items, isMarked: false),
                  child: Text('Hapus semua tanda di $whole'),
                )
              else
                ElevatedButton(
                  onPressed: () => mark(items, isMarked: true),
                  child: Text('Tandai seluruh $whole'),
                ),
              const SizedBox(height: 10),
              OutlinedButton(
                style: _outlined,
                onPressed: () {
                  Navigator.pop(sheet);
                  onOpen(marked);
                },
                child: Text(openLabel(marked)),
              ),
            ],
          ),
        ),
      );
    },
  ),
);

final _outlined = OutlinedButton.styleFrom(
  foregroundColor: AppColors.forestGreen,
  minimumSize: const Size(double.infinity, 52),
  side: const BorderSide(color: AppColors.sage),
  shape: RoundedRectangleBorder(
    borderRadius: BorderRadius.circular(AppRadius.md),
  ),
);

class _MarkCell extends StatelessWidget {
  const _MarkCell({
    required this.number,
    required this.isMarked,
    required this.onTap,
  });

  final int number;
  final bool isMarked;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(10),
      side: BorderSide(
        color: isMarked ? AppColors.forestGreen : AppColors.border,
      ),
    );

    return Semantics(
      checked: isMarked,
      child: Material(
        color: isMarked ? AppColors.forestGreen : AppColors.surface,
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
                fontWeight: FontWeight.w500,
                color: isMarked ? Colors.white : AppColors.textPrimary,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
