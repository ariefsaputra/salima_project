import 'package:flutter/material.dart';

import '../../../../core/theme/app_icons.dart';
import '../../data/models/surah.dart';

/// Pilihan surah untuk membatasi pencarian. Mengembalikan null jika ditutup
/// tanpa memilih, dan `surah: null` untuk semua surah.
Future<({Surah? surah})?> showSurahFilter(
  BuildContext context, {
  required List<Surah> surahs,
  required Surah? selected,
}) {
  FocusScope.of(context).unfocus();

  return showModalBottomSheet<({Surah? surah})>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (context) => DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.6,
      maxChildSize: 0.9,
      builder: (context, controller) {
        final colors = Theme.of(context).colorScheme;

        return ListView.builder(
          controller: controller,
          itemCount: surahs.length + 1,
          itemBuilder: (context, index) {
            final surah = index == 0 ? null : surahs[index - 1];
            final isSelected = surah?.number == selected?.number;

            return ListTile(
              title: Text(
                surah == null
                    ? 'Semua surah'
                    : '${surah.number}. ${surah.nameLatin}',
              ),
              selected: isSelected,
              trailing: isSelected
                  ? Icon(AppIcons.checkCircle, color: colors.primary)
                  : null,
              onTap: () => Navigator.pop(context, (surah: surah)),
            );
          },
        );
      },
    ),
  );
}
