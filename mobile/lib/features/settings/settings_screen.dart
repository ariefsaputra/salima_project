import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_icons.dart';
import '../../core/widgets/menu_card.dart';
import '../prayer/presentation/widgets/prayer_reminder_card.dart';
import '../quran/data/models/recitation_download.dart';
import '../quran/presentation/providers/recitation_download_provider.dart';
import '../quran/presentation/providers/reciter_provider.dart';
import '../quran/presentation/providers/spoken_translation_provider.dart';
import '../quran/presentation/providers/translation_provider.dart';
import '../quran/presentation/screens/recitation_downloads_screen.dart';
import '../quran/presentation/screens/reciter_screen.dart';
import '../quran/presentation/screens/translation_screen.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final reciter = ref.watch(selectedReciterProvider).value;
    final translation = ref.watch(selectedTranslationProvider).value;
    final view = ref.watch(translationViewProvider).value;
    final spoken = ref.watch(spokenTranslationProvider).value ?? false;
    final downloads = ref.watch(recitationDownloadsProvider).value;
    final count = downloads?.items.length ?? 0;

    void push(Widget screen) =>
        Navigator.push(context, MaterialPageRoute(builder: (_) => screen));

    return Scaffold(
      appBar: AppBar(title: const Text('Pengaturan')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: [
          const PrayerReminderCard(),
          const SizedBox(height: 10),
          MenuCard(
            icon: AppIcons.translate,
            title: 'Terjemahan',
            subtitle: [?translation?.label, ?view?.label].join(' · '),
            onTap: () => push(const TranslationScreen()),
          ),
          MenuCard(
            icon: AppIcons.microphone,
            title: 'Qari murottal',
            subtitle: [
              ?reciter?.label,
              if (spoken) 'dengan terjemahan',
            ].join(' · '),
            onTap: () => push(const ReciterScreen()),
          ),
          MenuCard(
            icon: AppIcons.downloadSimple,
            title: 'Murottal offline',
            subtitle: count == 0
                ? 'Belum ada surah yang diunduh'
                : '$count surah · ${fileSizeLabel(downloads!.bytes)}',
            onTap: () => push(const RecitationDownloadsScreen()),
          ),
        ],
      ),
    );
  }
}
