import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_icons.dart';
import '../../core/widgets/menu_card.dart';
import '../about/about_screen.dart';
import '../quran/presentation/providers/bookmark_provider.dart';
import '../quran/presentation/screens/bookmark_list_screen.dart';

class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final text = Theme.of(context).textTheme;
    final bookmarks = ref.watch(bookmarksProvider).value?.items.length ?? 0;

    void push(Widget screen) =>
        Navigator.push(context, MaterialPageRoute(builder: (_) => screen));

    return Scaffold(
      appBar: AppBar(title: const Text('Profil')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: [
          Row(
            children: [
              const CircleAvatar(
                radius: 32,
                backgroundColor: AppColors.sage,
                child: Icon(
                  AppIcons.userCircleFill,
                  size: 44,
                  color: AppColors.forestGreen,
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Tamu', style: text.titleLarge),
                    const SizedBox(height: 2),
                    Text(
                      'Salima dapat dipakai tanpa masuk akun.',
                      style: text.bodySmall,
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 24),
          MenuCard(
            icon: AppIcons.bookmarkSimple,
            title: 'Bookmark',
            subtitle: bookmarks == 0
                ? 'Belum ada ayat tersimpan'
                : '$bookmarks ayat tersimpan',
            onTap: () => push(const BookmarkListScreen()),
          ),
          MenuCard(
            icon: AppIcons.info,
            title: 'Tentang Aplikasi',
            subtitle: 'Versi, sumber, dan lisensi',
            onTap: () => push(const AboutScreen()),
          ),
        ],
      ),
    );
  }
}
