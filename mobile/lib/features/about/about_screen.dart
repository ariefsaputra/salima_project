import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_icons.dart';
import '../../core/widgets/icon_tile.dart';
import '../splash/widgets/splash_logo.dart';

class AboutScreen extends StatelessWidget {
  const AboutScreen({super.key});

  /// Samakan dengan `version` di pubspec.yaml; ada tes yang memeriksanya.
  static const version = '1.0.0-beta.12';

  static const _sources = [
    (
      AppIcons.bookOpen,
      'Teks dan terjemahan Al-Qur\'an',
      'Disediakan oleh Quran Foundation (quran.foundation). '
          'Terjemahan Indonesia: King Fahad Quran Complex dan Kementerian '
          'Agama RI. Sebagian ayat sifat Allah memakai terjemahan dari '
          'QuranEnc.com, yang sumbernya tertulis di bawah ayatnya.',
    ),
    (
      AppIcons.bookOpenText,
      'Font mushaf',
      // Kalimat kredit dari ketentuan font Quran Foundation. Jangan diubah.
      // https://api-docs.quran.foundation/docs/tutorials/fonts/font-rendering/
      'Quran fonts provided by Quran Foundation.',
    ),
    (
      AppIcons.translate,
      'Susunan dan akar kata',
      // Kedua sumber dan tautannya diminta ketentuan korpus dan Tanzil.
      'Quranic Arabic Corpus 0.4, hak cipta Kais Dukes, lisensi GNU GPL '
          '(http://corpus.quran.com), dengan teks Arab dari Tanzil '
          '(http://tanzil.info). Arti per kata disediakan oleh Quran '
          'Foundation.',
    ),
    (
      AppIcons.tafsir,
      'Tafsir Al-Qur\'an',
      // Kredit ini diminta ketentuan QuranEnc: quranenc.com/en/home/api
      'Tafsir berbahasa Indonesia dari QuranEnc.com, tanpa perubahan. Kitab '
          'lainnya disediakan oleh Quran Foundation.',
    ),
    (
      AppIcons.play,
      'Murottal Al-Qur\'an',
      // Kredit qari dan Quran Foundation diminta ketentuan 3.1 d.
      'Disediakan oleh Quran Foundation. Nama qari tercantum di pemutar, '
          'pilihan qari, dan daftar unduhan. Suara terjemahannya '
          'buatan mesin dengan model Supertonic 3 dari Supertone.',
    ),
    (
      AppIcons.textAa,
      'Font Uthmani Hafs',
      'Hak cipta King Fahd Glorious Quran Printing Complex.',
    ),
    (
      AppIcons.mosque,
      'Jadwal salat',
      'Disediakan oleh MyQuran (api.myquran.com).',
    ),
    (
      AppIcons.calendarDots,
      'Kalender hijriah',
      'Dihitung dengan kriteria MABIMS yang dipakai Kementerian Agama, dan '
          'dapat berbeda sehari dari hasil sidang isbat. Hadis tentang puasa '
          'dari HadeethEnc.com, tanpa perubahan.',
    ),
    (
      AppIcons.handsPraying,
      'Dzikir dan doa',
      // Kredit ini diminta ketentuan HadeethEnc: hadeethenc.com/ar/api-docs
      'Teks hadis, terjemahan, dan derajatnya dari HadeethEnc.com, tanpa '
          'perubahan. Hanya hadis sahih riwayat Bukhari atau Muslim.',
    ),
    (
      AppIcons.mapTrifold,
      'Batas wilayah kabupaten/kota',
      'geoBoundaries (geoboundaries.org), dari data BPS, World Food '
          'Programme, dan OCHA. Lisensi CC BY 3.0 IGO, bentuknya '
          'disederhanakan. Lokasi Anda dicocokkan di HP dan tidak dikirim '
          'ke mana pun.',
    ),
    (
      AppIcons.textT,
      'Font antarmuka',
      'Inter, Plus Jakarta Sans, dan Noto Naskh Arabic, '
          'dengan lisensi SIL Open Font License 1.1.',
    ),
    (AppIcons.code, 'Ikon', 'Dibuat khusus untuk Salima.'),
  ];

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(title: const Text('Tentang Aplikasi')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
          children: [
            const SplashLogo(),
            const SizedBox(height: 12),
            Text(
              'Versi $version',
              textAlign: TextAlign.center,
              style: text.bodySmall,
            ),
            const SizedBox(height: 32),
            Text('Sumber & Lisensi', style: text.titleLarge),
            const SizedBox(height: 12),
            Card(
              child: Column(
                children: [
                  for (final (index, (icon, title, credit))
                      in _sources.indexed) ...[
                    if (index > 0) const Divider(height: 1),
                    ListTile(
                      leading: IconTile(icon),
                      title: Text(title, style: text.labelLarge),
                      subtitle: Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Text(credit, style: text.bodySmall),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 16),
            Card(
              clipBehavior: Clip.antiAlias,
              child: ListTile(
                leading: const IconTile(AppIcons.code),
                title: Text('Lisensi perangkat lunak', style: text.labelLarge),
                trailing: const Icon(
                  AppIcons.caretRight,
                  color: AppColors.forestGreen,
                ),
                onTap: () => showLicensePage(
                  context: context,
                  applicationName: 'Salima',
                  applicationVersion: version,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
