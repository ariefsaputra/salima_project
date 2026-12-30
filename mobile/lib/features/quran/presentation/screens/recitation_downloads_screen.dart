import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_icons.dart';
import '../../../../core/widgets/icon_tile.dart';
import '../../data/models/recitation_download.dart';
import '../providers/recitation_download_provider.dart';

/// Surah yang disimpan di HP, beserta pengaturan unduhannya.
class RecitationDownloadsScreen extends ConsumerWidget {
  const RecitationDownloadsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final text = Theme.of(context).textTheme;
    final downloads =
        ref.watch(recitationDownloadsProvider).value ??
        const RecitationDownloads();
    final items = downloads.items.values.toList()
      ..sort(
        (a, b) => a.surahNumber != b.surahNumber
            ? a.surahNumber.compareTo(b.surahNumber)
            : a.reciter.label.compareTo(b.reciter.label),
      );

    return Scaffold(
      appBar: AppBar(title: const Text('Murottal Offline')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          Card(
            clipBehavior: Clip.antiAlias,
            child: SwitchListTile(
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 14,
                vertical: 4,
              ),
              secondary: const IconTile.gold(AppIcons.wifiHigh),
              title: Text(
                'Hanya lewat Wi-Fi',
                style: text.titleMedium?.copyWith(fontSize: 15),
              ),
              subtitle: Text(
                'Unduhan berhenti saat HP memakai data seluler',
                style: text.bodySmall,
              ),
              value: downloads.wifiOnly,
              onChanged: ref
                  .read(recitationDownloadsProvider.notifier)
                  .setWifiOnly,
            ),
          ),
          const SizedBox(height: 24),
          if (items.isEmpty)
            Text(
              'Belum ada surah yang diunduh. Buka sebuah surah di tab '
              'Al-Qur\'an, lalu tekan Unduh.',
              style: text.bodyMedium,
              textAlign: TextAlign.center,
            )
          else ...[
            Text(
              '${items.length} surah · ${fileSizeLabel(downloads.bytes)}',
              style: text.titleMedium,
            ),
            const SizedBox(height: 8),
            Card(
              child: Column(
                children: [
                  for (final (index, item) in items.indexed) ...[
                    if (index > 0) const Divider(height: 1),
                    _DownloadTile(item: item, downloads: downloads),
                  ],
                ],
              ),
            ),
          ],
          const SizedBox(height: 16),
          Text(
            'Audio disediakan oleh Quran Foundation dan tersimpan di dalam '
            'aplikasi Salima saja.',
            style: text.bodySmall,
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}

class _DownloadTile extends ConsumerWidget {
  const _DownloadTile({required this.item, required this.downloads});

  final RecitationDownload item;
  final RecitationDownloads downloads;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final text = Theme.of(context).textTheme;
    final key = item.key;
    final isActive = downloads.active == key;
    final isBusy = isActive || downloads.waiting.contains(key);
    final error = downloads.errors[key];
    final status = isActive
        ? 'Mengunduh ${item.files.length} dari ${item.total} berkas'
        : isBusy
        ? 'Menunggu giliran'
        : item.isComplete
        ? fileSizeLabel(item.bytes)
        : 'Belum selesai, ${item.files.length} dari ${item.total} berkas';

    return ListTile(
      title: Text(item.surahName, style: text.labelLarge),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(item.reciter.label, style: text.bodySmall),
          Text(status, style: text.bodySmall),
          if (error != null)
            Text(
              error,
              style: text.bodySmall?.copyWith(color: AppColors.error),
            ),
          if (isActive)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: LinearProgressIndicator(
                value: item.files.length / item.total,
              ),
            ),
        ],
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (!isBusy && !item.isComplete)
            IconButton(
              tooltip: 'Lanjutkan unduhan ${item.surahName}',
              color: AppColors.forestGreen,
              icon: const Icon(AppIcons.arrowClockwise, size: 20),
              onPressed: () =>
                  ref.read(recitationDownloadsProvider.notifier).resume(key),
            ),
          IconButton(
            tooltip: isBusy
                ? 'Batalkan unduhan ${item.surahName}'
                : 'Hapus unduhan ${item.surahName}',
            icon: Icon(isBusy ? AppIcons.x : AppIcons.trash, size: 20),
            onPressed: () => _remove(context, ref, ask: !isBusy),
          ),
        ],
      ),
    );
  }

  Future<void> _remove(
    BuildContext context,
    WidgetRef ref, {
    required bool ask,
  }) async {
    final notifier = ref.read(recitationDownloadsProvider.notifier);
    if (ask) {
      final sure = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text('Hapus unduhan ${item.surahName}?'),
          content: Text(
            'Bacaan ${item.reciter.name} untuk surah ini tetap bisa diputar '
            'lewat internet.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Batal'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Ya, hapus'),
            ),
          ],
        ),
      );
      if (sure != true) return;
    }
    await notifier.remove(item.key);
  }
}
