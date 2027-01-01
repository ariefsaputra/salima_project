import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_icons.dart';
import '../../data/models/surah.dart';
import '../providers/recitation_download_provider.dart';
import '../providers/reciter_provider.dart';
import '../screens/recitation_downloads_screen.dart';
import 'mushaf_ornaments.dart';

/// Mengunduh surah ini dari qari yang sedang dipilih.
class RecitationDownloadButton extends ConsumerWidget {
  const RecitationDownloadButton({super.key, required this.surah});

  final Surah surah;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final reciter = ref.watch(selectedReciterProvider).value;
    final downloads = ref.watch(recitationDownloadsProvider).value;
    if (reciter == null || downloads == null) return const SizedBox.shrink();

    final key = (reciterId: reciter.id, surahNumber: surah.number);
    final item = downloads.items[key];
    final isActive = downloads.active == key;

    void open() => Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const RecitationDownloadsScreen()),
    );
    Future<void> start() async {
      final messenger = ScaffoldMessenger.of(context);
      final notifier = ref.read(recitationDownloadsProvider.notifier);
      await notifier.download(surah, reciter);
      if (!context.mounted) return;

      final error = ref.read(recitationDownloadsProvider).value?.errors[key];
      if (error == null) return;
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(error)));
    }

    final (icon, label, onPressed) = switch (item) {
      _ when isActive => (
        AppIcons.downloadSimple,
        'Mengunduh ${item!.files.length}/${item.total}',
        open,
      ),
      _ when downloads.waiting.contains(key) => (
        AppIcons.clock,
        'Menunggu giliran',
        open,
      ),
      null => (AppIcons.downloadSimple, 'Unduh', start),
      _ when item.isComplete => (AppIcons.check, 'Tersimpan', open),
      _ => (AppIcons.arrowClockwise, 'Lanjutkan unduhan', start),
    };

    return OutlinedButton.icon(
      style: OutlinedButton.styleFrom(
        backgroundColor: MushafColors.paper,
        side: const BorderSide(color: MushafColors.gold),
      ),
      onPressed: onPressed,
      icon: Icon(icon, size: 18),
      label: Text(label),
    );
  }
}
