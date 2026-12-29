import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/widgets/icon_tile.dart';
import '../splash/widgets/splash_logo.dart';

class AboutScreen extends StatelessWidget {
  const AboutScreen({super.key});

  static const _version = '1.0.0';

  static const _sources = [
    (
      Icons.menu_book_rounded,
      'Teks dan terjemahan Al-Qur\'an',
      'Disediakan oleh Quran Foundation (quran.foundation). '
          'Terjemahan Indonesia: Kementerian Agama RI.',
    ),
    (
      Icons.auto_stories_outlined,
      'Font mushaf',
      // Kalimat kredit dari ketentuan font Quran Foundation. Jangan diubah.
      // https://api-docs.quran.foundation/docs/tutorials/fonts/font-rendering/
      'Quran fonts provided by Quran Foundation.',
    ),
    (
      Icons.font_download_outlined,
      'Font Uthmani Hafs',
      'Hak cipta King Fahd Glorious Quran Printing Complex.',
    ),
    (
      Icons.mosque_outlined,
      'Jadwal salat dan tanggal hijriah',
      'Disediakan oleh MyQuran (api.myquran.com). Tanggal hijriah memakai '
          'hitungan kalender Ummul Qura dan dapat berbeda dari ketetapan '
          'Kementerian Agama.',
    ),
    (
      Icons.map_outlined,
      'Batas wilayah kabupaten/kota',
      'geoBoundaries (geoboundaries.org), dari data BPS, World Food '
          'Programme, dan OCHA. Lisensi CC BY 3.0 IGO, bentuknya '
          'disederhanakan. Lokasi Anda dicocokkan di HP dan tidak dikirim '
          'ke mana pun.',
    ),
    (
      Icons.text_fields_rounded,
      'Font antarmuka',
      'Inter, Plus Jakarta Sans, dan Noto Naskh Arabic, '
          'dengan lisensi SIL Open Font License 1.1.',
    ),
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
              'Versi $_version',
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
                leading: const IconTile(Icons.code_rounded),
                title: Text('Lisensi perangkat lunak', style: text.labelLarge),
                trailing: const Icon(
                  Icons.chevron_right_rounded,
                  color: AppColors.forestGreen,
                ),
                onTap: () => showLicensePage(
                  context: context,
                  applicationName: 'Salima',
                  applicationVersion: _version,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
