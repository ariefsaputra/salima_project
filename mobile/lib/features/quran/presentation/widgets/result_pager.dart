import 'package:flutter/material.dart';

import '../../../../core/theme/app_icons.dart';
import '../../../../core/theme/app_palette.dart';
import '../../data/models/verse_search.dart';

/// "1 – 10 dari 42 ayat" dan tombol nomor halaman.
class ResultPager extends StatelessWidget {
  const ResultPager({
    super.key,
    required this.result,
    required this.onSelected,
  });

  static const _visiblePages = 5;

  final VerseSearchResult result;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) {
    final VerseSearchResult(:page, :totalPages, :totalVerses) = result;
    final first = (page - 1) * VerseSearchResult.perPage + 1;
    final last = first + result.verses.length - 1;
    final start = (page - _visiblePages ~/ 2).clamp(
      1,
      (totalPages - _visiblePages + 1).clamp(1, totalPages),
    );
    final end = (start + _visiblePages - 1).clamp(1, totalPages);

    return Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      runSpacing: 4,
      children: [
        Text(
          '$first – $last dari $totalVerses ayat',
          style: Theme.of(context).textTheme.bodySmall,
        ),
        if (totalPages > 1)
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              _arrow(
                'Hasil sebelumnya',
                AppIcons.caretLeft,
                page > 1 ? page - 1 : null,
              ),
              for (var number = start; number <= end; number++)
                _PageButton(
                  number: number,
                  selected: number == page,
                  onTap: () => onSelected(number),
                ),
              _arrow(
                'Hasil berikutnya',
                AppIcons.caretRight,
                page < totalPages ? page + 1 : null,
              ),
            ],
          ),
      ],
    );
  }

  Widget _arrow(String tooltip, IconData icon, int? target) => IconButton(
    tooltip: tooltip,
    icon: Icon(icon, size: 18),
    constraints: const BoxConstraints.tightFor(width: 32, height: 48),
    padding: EdgeInsets.zero,
    onPressed: target == null ? null : () => onSelected(target),
  );
}

class _PageButton extends StatelessWidget {
  const _PageButton({
    required this.number,
    required this.selected,
    required this.onTap,
  });

  final int number;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final palette = AppPalette.of(context);

    return Semantics(
      button: true,
      selected: selected,
      label: 'Halaman hasil $number',
      excludeSemantics: true,
      child: InkWell(
        onTap: selected ? null : onTap,
        borderRadius: BorderRadius.circular(10),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 7),
          child: Container(
            constraints: const BoxConstraints(minWidth: 32, minHeight: 34),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: selected ? colors.primary : palette.card,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: selected ? colors.primary : palette.border,
              ),
            ),
            child: Text(
              '$number',
              textScaler: TextScaler.noScaling,
              style: TextStyle(
                fontSize: number > 99 ? 11 : 13,
                fontWeight: FontWeight.w600,
                color: selected ? colors.onPrimary : colors.onSurface,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
