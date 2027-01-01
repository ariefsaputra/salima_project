import 'package:flutter/material.dart';

import '../../data/models/quran_ayah.dart';
import 'uthmani_text.dart';

/// Teks ayat dengan terjemahan satu ayat penuh di bawahnya.
class AyahWithTranslation extends StatelessWidget {
  const AyahWithTranslation({super.key, required this.ayah});

  final QuranAyah ayah;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        UthmaniText(
          ayah.words.take(ayah.words.length - 1).join(' '),
          ayahNumber: ayah.words.last,
        ),
        if (ayah.translation.isNotEmpty) ...[
          const SizedBox(height: 12),
          Text(ayah.translation, style: Theme.of(context).textTheme.bodyMedium),
        ],
      ],
    );
  }
}
