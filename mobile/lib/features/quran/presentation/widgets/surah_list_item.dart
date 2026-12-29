import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/number_badge.dart';
import '../../data/models/surah.dart';

class SurahListItem extends StatelessWidget {
  const SurahListItem({super.key, required this.surah, this.onTap});

  final Surah surah;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;

    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(
          children: [
            NumberBadge(surah.number),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    surah.nameLatin,
                    style: text.titleMedium?.copyWith(fontSize: 15),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    [
                      '${surah.numberOfAyahs} Ayat',
                      if (surah.revelation.isNotEmpty) surah.revelation,
                      if (surah.translation.isNotEmpty) surah.translation,
                    ].join(' · '),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: text.bodySmall,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Text(
              surah.nameArabic,
              textDirection: TextDirection.rtl,
              style: const TextStyle(
                fontSize: 22,
                color: AppColors.textPrimary,
                fontFamily: AppTypography.arabicFont,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
