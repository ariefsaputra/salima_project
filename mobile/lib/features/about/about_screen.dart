import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../splash/widgets/splash_logo.dart';

class AboutScreen extends StatelessWidget {
  const AboutScreen({super.key});

  static const _version = '1.0.0';

  static const _sources = [
    (
      'Teks dan terjemahan Al-Qur\'an',
      'Disediakan oleh Quran Foundation (quran.foundation). '
          'Terjemahan Indonesia: Kementerian Agama RI.',
    ),
    (
      'Font mushaf',
      // Kalimat kredit dari ketentuan font Quran Foundation. Jangan diubah.
      // https://api-docs.quran.foundation/docs/tutorials/fonts/font-rendering/
      'Quran fonts provided by Quran Foundation.',
    ),
    (
      'Font Uthmani Hafs',
      'Hak cipta King Fahd Glorious Quran Printing Complex.',
    ),
    ('Jadwal salat', 'Disediakan oleh MyQuran (api.myquran.com).'),
    (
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
                  for (final (index, (title, credit)) in _sources.indexed) ...[
                    if (index > 0) const Divider(height: 1),
                    ListTile(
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
