import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/account/account_repository.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_icons.dart';
import '../../core/widgets/menu_card.dart';
import '../about/about_screen.dart';
import '../quran/presentation/providers/bookmark_provider.dart';
import '../quran/presentation/screens/bookmark_list_screen.dart';
import '../settings/settings_screen.dart';
import 'account_controller.dart';
import 'account_photo.dart';
import 'google_sign_in_button.dart';

class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final text = Theme.of(context).textTheme;
    final bookmarks = ref.watch(bookmarksProvider).value?.items.length ?? 0;

    final account = ref.watch(accountProvider).value;
    final google = account?.google;
    final busy = ref.watch(accountControllerProvider);

    void push(Widget screen) =>
        Navigator.push(context, MaterialPageRoute(builder: (_) => screen));

    return Scaffold(
      appBar: AppBar(title: const Text('Profil')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: [
          Row(
            children: [
              const AccountPhoto(
                size: 64,
                fallback: CircleAvatar(
                  radius: 32,
                  backgroundColor: AppColors.sage,
                  child: Icon(
                    AppIcons.userFill,
                    size: 44,
                    color: AppColors.forestGreen,
                  ),
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(google?.name ?? 'Tamu', style: text.titleLarge),
                    const SizedBox(height: 2),
                    Text(
                      google == null
                          ? 'Salima dapat dipakai tanpa masuk akun.'
                          : google.email ?? 'Masuk dengan akun Google',
                      style: text.bodySmall,
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 24),
          if (google == null) ...[
            const GoogleSignInButton(),
            const SizedBox(height: 8),
            Text(
              'Opsional. Bookmark dan Terakhir Dibaca di HP ini ikut pindah, '
              'dan bisa dibuka lagi saat berganti HP.',
              style: text.bodySmall,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 24),
          ],
          MenuCard(
            icon: AppIcons.bookmarkSimple,
            title: 'Bookmark',
            subtitle: bookmarks == 0
                ? 'Belum ada ayat tersimpan'
                : '$bookmarks ayat tersimpan',
            onTap: () => push(const BookmarkListScreen()),
          ),
          MenuCard(
            icon: AppIcons.gear,
            title: 'Pengaturan',
            subtitle: 'Pengingat salat, qari, dan murottal offline',
            onTap: () => push(const SettingsScreen()),
          ),
          MenuCard(
            icon: AppIcons.info,
            title: 'Tentang Aplikasi',
            subtitle: 'Versi, sumber, dan lisensi',
            onTap: () => push(const AboutScreen()),
          ),
          if (google != null)
            MenuCard(
              icon: AppIcons.signOut,
              title: 'Keluar',
              subtitle: busy
                  ? 'Mohon tunggu…'
                  : 'Kembali memakai Salima sebagai tamu',
              onTap: busy ? null : () => _signOut(context, ref),
            ),
          // Tamu baru punya data di server setelah akun tamunya dibuat.
          // Sengaja bukan kartu menu dan diberi jarak, supaya tidak tertekan
          // saat ingin memilih menu lain.
          if (account != null) ...[
            const SizedBox(height: 32),
            FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: Theme.of(context).colorScheme.error,
                foregroundColor: Theme.of(context).colorScheme.onError,
                minimumSize: const Size(double.infinity, 52),
                shape: const StadiumBorder(),
              ),
              onPressed: busy
                  ? null
                  : () => _deleteAccount(context, ref, google),
              icon: const Icon(AppIcons.trash, size: 20),
              label: Text(google == null ? 'Hapus data tamu' : 'Hapus akun'),
            ),
          ],
        ],
      ),
    );
  }

  Future<void> _signOut(BuildContext context, WidgetRef ref) async {
    final sure = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Keluar dari akun?'),
        content: const Text(
          'Bookmark dan Terakhir Dibaca dihapus dari HP ini, tetapi tetap '
          'tersimpan di akun Google Anda. Masuk lagi untuk membukanya.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Batal'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Ya, keluar'),
          ),
        ],
      ),
    );
    if (sure != true || !context.mounted) return;

    await reportAccountAction(context, () async {
      await ref.read(accountControllerProvider.notifier).signOut();
      return 'Anda sudah keluar.';
    });
  }

  Future<void> _deleteAccount(
    BuildContext context,
    WidgetRef ref,
    GoogleProfile? google,
  ) async {
    final sure = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(google == null ? 'Hapus data tamu?' : 'Hapus akun Salima?'),
        content: Text(
          google == null
              ? 'Bookmark dan Terakhir Dibaca dihapus dari HP ini dan dari '
                    'server Salima. Data ini tidak bisa dikembalikan.'
              : 'Akun ${google.email ?? google.name}, Bookmark, dan Terakhir '
                    'Dibaca dihapus dari HP ini dan dari server Salima. Data '
                    'ini tidak bisa dikembalikan.\n\n'
                    'Akun Google Anda sendiri tidak terhapus.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(context).colorScheme.error,
              foregroundColor: Theme.of(context).colorScheme.onError,
            ),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Ya, hapus'),
          ),
        ],
      ),
    );
    if (sure != true || !context.mounted) return;

    await reportAccountAction(context, () async {
      await ref.read(accountControllerProvider.notifier).deleteAccount();
      return google == null
          ? 'Data tamu sudah dihapus.'
          : 'Akun Salima sudah dihapus.';
    });
  }
}
