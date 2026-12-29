import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_icons.dart';
import '../../data/models/prayer_time_entry.dart';
import '../../data/repositories/device_location.dart';
import '../providers/prayer_location_provider.dart';

String explainLocationIssue(LocationIssue issue) => switch (issue) {
  LocationIssue.denied ||
  LocationIssue.deniedForever => 'Izin lokasi belum diberikan.',
  LocationIssue.serviceOff => 'Lokasi HP sedang mati.',
  LocationIssue.unavailable => 'Lokasi HP belum dapat ditemukan.',
  LocationIssue.outsideIndonesia =>
    'Jadwal salat baru tersedia untuk wilayah Indonesia.',
};

String locationIssueAction(LocationIssue issue) => switch (issue) {
  LocationIssue.denied => 'Gunakan lokasi saya',
  LocationIssue.deniedForever => 'Buka pengaturan izin',
  LocationIssue.serviceOff => 'Nyalakan lokasi',
  LocationIssue.unavailable || LocationIssue.outsideIndonesia => 'Coba lagi',
};

Future<void> _resolve(WidgetRef ref, LocationIssue issue) async {
  // Sepulang dari pengaturan, lokasi diperiksa ulang otomatis.
  final device = ref.read(deviceLocationProvider);
  switch (issue) {
    case LocationIssue.deniedForever:
      await device.openAppSettings();
    case LocationIssue.serviceOff:
      await device.openLocationSettings();
    case LocationIssue.denied ||
        LocationIssue.unavailable ||
        LocationIssue.outsideIndonesia:
      await ref.read(prayerLocationProvider.notifier).refresh(ask: true);
  }
}

/// Penjelasan saat jadwal masih memakai kota bawaan. Kosong jika kotanya sudah
/// dari lokasi pengguna.
class PrayerLocationNotice extends ConsumerWidget {
  const PrayerLocationNotice({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final location = ref.watch(prayerLocationProvider).value;
    final issue = location?.issue;
    if (location == null || issue == null || location.isLocated) {
      return const SizedBox.shrink();
    }

    final text = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Card(
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Jadwal untuk ${cityLabel(location.city.name)}',
                style: text.labelLarge,
              ),
              const SizedBox(height: 4),
              Text(explainLocationIssue(issue), style: text.bodySmall),
              TextButton.icon(
                onPressed: () => _resolve(ref, issue),
                icon: const Icon(AppIcons.gpsFix, size: 18),
                label: Text(locationIssueAction(issue)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Memperbarui kota dari lokasi terkini.
class RefreshLocationButton extends ConsumerStatefulWidget {
  const RefreshLocationButton({super.key});

  @override
  ConsumerState<RefreshLocationButton> createState() =>
      _RefreshLocationButtonState();
}

class _RefreshLocationButtonState extends ConsumerState<RefreshLocationButton> {
  bool _busy = false;

  Future<void> _refresh() async {
    setState(() => _busy = true);
    final location = await ref
        .read(prayerLocationProvider.notifier)
        .refresh(ask: true);
    if (!mounted) return;
    setState(() => _busy = false);

    final issue = location.issue;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            issue == null
                ? 'Jadwal mengikuti ${cityLabel(location.city.name)}.'
                : explainLocationIssue(issue),
          ),
          action: switch (issue) {
            LocationIssue.deniedForever ||
            LocationIssue.serviceOff => SnackBarAction(
              label: 'Pengaturan',
              onPressed: () {
                if (mounted) _resolve(ref, issue!);
              },
            ),
            _ => null,
          },
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: 'Perbarui lokasi',
      onPressed: _busy ? null : _refresh,
      icon: _busy
          ? const SizedBox.square(
              dimension: 18,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : const Icon(AppIcons.gpsFix, size: 20, color: AppColors.forestGreen),
    );
  }
}
