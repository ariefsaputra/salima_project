import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_icons.dart';
import '../../../../core/widgets/icon_tile.dart';
import '../providers/prayer_reminder_provider.dart';

/// Tombol nyala/mati pengingat salat. Kosong jika HP belum didukung.
class PrayerReminderCard extends ConsumerWidget {
  const PrayerReminderCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(prayerReminderProvider).value;
    if (settings == null) return const SizedBox.shrink();

    final device = ref.read(reminderDeviceProvider);
    final text = Theme.of(context).textTheme;
    final (problem, action, onAction) = switch (settings.permissions) {
      (notifications: false, exact: _, autostart: _) => (
        'Notifikasi Salima sedang dimatikan di HP ini.',
        'Buka pengaturan notifikasi',
        device.openNotificationSettings,
      ),
      (notifications: _, exact: false, autostart: _) => (
        'Pengingat bisa terlambat, karena izin alarm belum diberikan.',
        'Izinkan alarm',
        device.openAlarmSettings,
      ),
      (notifications: _, exact: _, autostart: false) => (
        'Izin "Mulai otomatis" mati. Setelah HP dinyalakan ulang atau Salima '
            'diperbarui, pengingat berhenti sampai aplikasi dibuka.',
        'Nyalakan "Mulai otomatis"',
        device.openAutostartSettings,
      ),
      _ => (
        null,
        'Pengingat tidak muncul?',
        () => _explain(context, device.openAppSettings),
      ),
    };

    return Card(
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SwitchListTile(
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 14,
              vertical: 4,
            ),
            secondary: const IconTile.gold(AppIcons.bellRinging),
            title: Text(
              'Pengingat salat',
              style: text.titleMedium?.copyWith(fontSize: 15),
            ),
            subtitle: Text(
              'Notifikasi 10 menit sebelum waktu salat',
              style: text.bodySmall,
            ),
            value: settings.enabled,
            onChanged: ref.read(prayerReminderProvider.notifier).setEnabled,
          ),
          if (settings.enabled) ...[
            if (problem != null)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Text(problem, style: text.bodySmall),
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 0, 4, 4),
              child: TextButton(onPressed: onAction, child: Text(action)),
            ),
          ],
        ],
      ),
    );
  }

  Future<void> _explain(BuildContext context, VoidCallback openSettings) =>
      showDialog(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Pengingat tidak muncul?'),
          content: const Text(
            'Sebagian HP, misalnya Xiaomi, Oppo, dan Vivo, menghentikan '
            'aplikasi yang sedang tidak dibuka.\n\n'
            'Di pengaturan aplikasi Salima, nyalakan "Mulai otomatis" dan ubah '
            '"Penghemat baterai" menjadi "Tanpa pembatasan". Namanya bisa '
            'sedikit berbeda di setiap HP.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Tutup'),
            ),
            TextButton(
              onPressed: () {
                Navigator.pop(context);
                openSettings();
              },
              child: const Text('Buka pengaturan'),
            ),
          ],
        ),
      );
}
