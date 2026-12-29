import 'package:flutter/material.dart';

import '../../../../core/widgets/number_badge.dart';
import '../../data/models/juz.dart';
import '../../data/models/surah.dart';
import '../screens/quran_reader_screen.dart';

/// Daftar 30 juz. Memilih satu juz membuka mushaf di awal juz itu.
class JuzSelector extends StatelessWidget {
  const JuzSelector({super.key, required this.surahs});

  final List<Surah> surahs;

  @override
  Widget build(BuildContext context) {
    final names = {for (final surah in surahs) surah.number: surah.nameLatin};
    final text = Theme.of(context).textTheme;

    return ListView.separated(
      padding: const EdgeInsets.only(bottom: 24),
      itemCount: Juz.all.length,
      separatorBuilder: (_, _) =>
          const Divider(height: 1, indent: 16, endIndent: 16),
      itemBuilder: (context, index) {
        final juz = Juz.all[index];
        final surah = names[juz.surahNumber] ?? 'Surah ${juz.surahNumber}';

        return ListTile(
          contentPadding: const EdgeInsets.symmetric(horizontal: 16),
          leading: NumberBadge(juz.number),
          title: Text('Juz ${juz.number}', style: text.titleMedium),
          subtitle: Text(
            'Mulai $surah ayat ${juz.ayahNumber}',
            style: text.bodySmall,
          ),
          trailing: Text('Hal. ${juz.startPage}', style: text.bodySmall),
          onTap: () => Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => QuranReaderScreen(
                initialPage: juz.startPage,
                start: (juz.surahNumber, juz.ayahNumber),
              ),
            ),
          ),
        );
      },
    );
  }
}
