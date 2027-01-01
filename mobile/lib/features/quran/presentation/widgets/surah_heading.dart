import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../data/models/surah.dart';
import 'mushaf_ornaments.dart';
import 'mushaf_page_view.dart';

/// Kepala surah bergaya lembar mushaf: nama surah, artinya, dan basmalah.
class SurahHeading extends StatelessWidget {
  const SurahHeading({super.key, required this.surah});

  final Surah surah;

  // Basmalah Al-Fatihah adalah ayat 1, dan At-Taubah tanpa basmalah.
  bool get _hasBasmalah => surah.number != 1 && surah.number != 9;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;

    return DecoratedBox(
      decoration: BoxDecoration(
        color: MushafColors.paper,
        border: Border.all(color: MushafColors.gold, width: 1.2),
      ),
      child: Padding(
        padding: const EdgeInsets.all(4),
        child: Column(
          children: [
            SizedBox(
              width: double.infinity,
              height: 62,
              child: SurahBanner(surah: surah, fontSize: 32),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
              child: Column(
                children: [
                  if (surah.translation.isNotEmpty) ...[
                    Text(
                      surah.translation,
                      textAlign: TextAlign.center,
                      style: text.titleMedium?.copyWith(
                        color: AppColors.forestGreen,
                      ),
                    ),
                    const SizedBox(height: 4),
                  ],
                  Text(
                    [
                      if (surah.revelation.isNotEmpty) surah.revelation,
                      '${surah.numberOfAyahs} Ayat',
                    ].join(' · '),
                    textAlign: TextAlign.center,
                    style: text.bodySmall,
                  ),
                  if (_hasBasmalah) ...[
                    const SizedBox(height: 12),
                    const OrnamentDivider(),
                    const SizedBox(height: 10),
                    const Basmalah(fontSize: 27),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
