import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/account/account_repository.dart';
import '../../core/network/api_exception.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_icons.dart';
import '../../core/widgets/menu_card.dart';
import '../about/about_screen.dart';
import '../quran/presentation/providers/bookmark_provider.dart';
import '../quran/presentation/screens/bookmark_list_screen.dart';
import '../settings/settings_screen.dart';
import 'account_controller.dart';

class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final text = Theme.of(context).textTheme;
    final bookmarks = ref.watch(bookmarksProvider).value?.items.length ?? 0;

    final google = ref.watch(accountProvider).value?.google;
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
            _GoogleButton(busy: busy, onPressed: () => _signIn(context, ref)),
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
                  ? 'Sedang keluar…'
                  : 'Kembali memakai Salima sebagai tamu',
              onTap: busy ? null : () => _signOut(context, ref),
            ),
        ],
      ),
    );
  }

  Future<void> _signIn(BuildContext context, WidgetRef ref) =>
      _report(context, () async {
        final account = await ref
            .read(accountControllerProvider.notifier)
            .signIn();
        return 'Masuk sebagai ${account.google!.name}.';
      });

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

    await _report(context, () async {
      await ref.read(accountControllerProvider.notifier).signOut();
      return 'Anda sudah keluar.';
    });
  }

  /// Menampilkan hasil [action], atau alasan kegagalannya.
  Future<void> _report(
    BuildContext context,
    Future<String> Function() action,
  ) async {
    final messenger = ScaffoldMessenger.of(context);
    String message;
    try {
      message = await action();
    } on ApiException catch (error) {
      message = error.message;
    } catch (error) {
      debugPrint('Akun: $error');
      message = 'Terjadi kesalahan. Coba lagi.';
    }
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }
}

/// Warna dan logonya mengikuti panduan merek Google.
class _GoogleButton extends StatelessWidget {
  const _GoogleButton({required this.busy, required this.onPressed});

  final bool busy;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => OutlinedButton(
    style: OutlinedButton.styleFrom(
      backgroundColor: Colors.white,
      foregroundColor: const Color(0xFF1F1F1F),
      disabledForegroundColor: const Color(0xFF1F1F1F),
      minimumSize: const Size(double.infinity, 52),
      side: const BorderSide(color: Color(0xFF747775)),
      shape: const StadiumBorder(),
    ),
    onPressed: busy ? null : onPressed,
    child: Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        busy
            ? const SizedBox.square(
                dimension: 20,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : Image.asset('assets/images/google_g.png', width: 20, height: 20),
        const SizedBox(width: 12),
        Flexible(child: Text(busy ? 'Menghubungkan…' : 'Masuk dengan Google')),
      ],
    ),
  );
}
