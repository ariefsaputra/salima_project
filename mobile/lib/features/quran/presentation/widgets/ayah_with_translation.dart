import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../data/models/quran_ayah.dart';
import 'mushaf_page_view.dart';
import 'translation_remark.dart';

/// Teks ayat dengan terjemahan satu ayat penuh di bawahnya.
class AyahWithTranslation extends StatelessWidget {
  const AyahWithTranslation({super.key, required this.ayah});

  final QuranAyah ayah;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          ayah.text,
          textDirection: TextDirection.rtl,
          style: const TextStyle(
            fontFamily: MushafFont.uthmani,
            fontSize: 26,
            height: 2,
            color: AppColors.textPrimary,
          ),
        ),
        if (ayah.translation.isNotEmpty) ...[
          const SizedBox(height: 12),
          Text(ayah.translation, style: Theme.of(context).textTheme.bodyMedium),
          TranslationRemark(ayah.remark),
        ],
      ],
    );
  }
}
