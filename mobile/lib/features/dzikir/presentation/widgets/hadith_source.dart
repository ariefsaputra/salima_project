import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_icons.dart';
import '../../../../core/theme/app_typography.dart';
import '../../data/dzikir.dart';

class ArabicText extends StatelessWidget {
  const ArabicText(
    this.text, {
    super.key,
    this.font = AppTypography.arabicFont,
    this.size = 24,
  });

  final String text;
  final String font;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      textDirection: TextDirection.rtl,
      style: TextStyle(
        fontFamily: font,
        fontSize: size,
        height: 2,
        color: AppColors.textPrimary,
      ),
    );
  }
}

/// Perawi dan derajat hadis. Dibuka untuk membaca hadis utuhnya.
class HadithSource extends StatelessWidget {
  const HadithSource(this.hadith, {super.key, this.expanded = false});

  final Hadith hadith;

  /// Hadisnya langsung terbuka.
  final bool expanded;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;

    return Theme(
      data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
      child: ExpansionTile(
        initiallyExpanded: expanded,
        tilePadding: EdgeInsets.zero,
        childrenPadding: const EdgeInsets.only(bottom: 12),
        trailing: const Icon(AppIcons.caretDown, size: 20),
        expandedCrossAxisAlignment: CrossAxisAlignment.stretch,
        title: Text(hadith.attribution, style: text.labelLarge),
        subtitle: Text(
          '${hadith.grade} · Baca hadis lengkap',
          style: text.bodySmall?.copyWith(color: AppColors.success),
        ),
        children: [
          ArabicText(hadith.arabic, size: 20),
          const SizedBox(height: 12),
          if (hadith.translation case final translation?)
            Text(translation, style: text.bodyMedium)
          else
            Text(
              'HadeethEnc belum menyediakan terjemahan Indonesia hadis ini.',
              style: text.bodySmall,
            ),
          const SizedBox(height: 12),
          SelectableText('Sumber: ${hadith.url}', style: text.bodySmall),
        ],
      ),
    );
  }
}
