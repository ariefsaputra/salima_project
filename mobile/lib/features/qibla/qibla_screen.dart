import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_icons.dart';
import '../../core/theme/app_radius.dart';
import '../prayer/data/repositories/device_location.dart';
import '../prayer/presentation/providers/prayer_location_provider.dart';
import '../prayer/presentation/widgets/prayer_location_notice.dart';
import 'data/device_compass.dart';
import 'data/qibla_direction.dart';
import 'qibla_provider.dart';
import 'widgets/qibla_dial.dart';

class QiblaScreen extends ConsumerWidget {
  const QiblaScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final qibla = ref.watch(qiblaProvider).value;

    return Scaffold(
      appBar: AppBar(title: const Text('Kiblat')),
      body: Align(
        // Kompas tidak bergeser saat petunjuk di bawahnya muncul.
        alignment: qibla?.bearing == null || qibla!.isTooClose
            ? Alignment.center
            : Alignment.topCenter,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          child: switch (qibla) {
            null => const _Searching(),
            QiblaState(:final issue?) => _LocationNeeded(issue: issue),
            QiblaState(isTooClose: true) => const _Message(
              icon: AppIcons.mapPin,
              title: 'Anda sudah dekat Ka\'bah',
              body:
                  'Dari jarak ini, lokasi perkiraan HP tidak cukup teliti '
                  'untuk menunjukkan arah kiblat. Ikuti arah saf atau '
                  'petunjuk di masjid setempat.',
            ),
            _ => _Compass(qibla: qibla),
          },
        ),
      ),
    );
  }
}

class _Compass extends ConsumerStatefulWidget {
  const _Compass({required this.qibla});

  final QiblaState qibla;

  @override
  ConsumerState<_Compass> createState() => _CompassState();
}

class _CompassState extends ConsumerState<_Compass> {
  bool _isFacing = false;

  /// Sekali getar setiap kali HP diarahkan ke kiblat. Magnet motor getar dapat
  /// mengganggu kompas sesaat, jadi HP harus benar-benar berpaling dahulu
  /// sebelum bergetar lagi.
  bool _canVibrate = true;

  double _headingOf(CompassReading reading) =>
      reading.heading + widget.qibla.field!.declination;

  bool _isDisturbed(CompassReading reading) =>
      widget.qibla.field!.isDisturbed(reading.fieldStrength);

  bool _isReliable(CompassReading reading) =>
      reading.accuracy != CompassAccuracy.low && !_isDisturbed(reading);

  void _onReading(CompassReading? reading) {
    if (reading == null || widget.qibla.field == null) return;
    final off = turnBetween(_headingOf(reading), widget.qibla.bearing!).abs();
    // Batas keluar lebih longgar, agar tidak berkedip di tepi.
    final isFacing =
        _isReliable(reading) && reading.isFlat && off <= (_isFacing ? 5 : 3);
    if (off > 10) _canVibrate = true;
    if (isFacing == _isFacing) return;
    if (isFacing && _canVibrate) {
      _canVibrate = false;
      unawaited(ref.read(deviceCompassProvider).vibrate());
    }
    setState(() => _isFacing = isFacing);
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(compassReadingProvider, (_, next) => _onReading(next.value));
    final compass = ref.watch(compassReadingProvider);
    final reading = compass.value;
    final text = Theme.of(context).textTheme;
    final bearing = widget.qibla.bearing!;
    final field = widget.qibla.field;

    final hasNoCompass =
        field == null ||
        compass.hasError ||
        (compass.hasValue && reading == null);
    final isReading = !hasNoCompass && reading != null;

    return Column(
      children: [
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 340),
          child: Semantics(
            image: true,
            label: 'Kompas kiblat',
            child: QiblaDial(
              heading: isReading ? _headingOf(reading) : 0,
              // Tanpa pembacaan, jarum di layar akan menunjuk ke arah yang salah.
              bearing: isReading ? bearing : null,
              isFacing: isReading && _isFacing,
            ),
          ),
        ),
        const SizedBox(height: 16),
        Text('Arah Kiblat', style: text.titleMedium),
        const SizedBox(height: 4),
        Text(
          '${bearing.round()}° ${directionName(bearing)}',
          textAlign: TextAlign.center,
          style: text.headlineLarge,
        ),
        Text('dari utara sejati', style: text.bodySmall),
        const SizedBox(height: 16),
        if (hasNoCompass)
          _Hint(
            icon: AppIcons.warning,
            title: 'Kompas HP tidak dapat dipakai',
            body: field == null
                ? 'Gunakan kompas lain untuk mencari arah di atas.'
                : 'Sensornya tidak ada atau tidak terbaca. Pada kompas biasa, '
                      'arah kiblat ada di angka '
                      '${normalizeDegrees(bearing - field.declination).round() % 360}°.',
          )
        else if (reading == null)
          Text('Membaca kompas…', style: text.bodyMedium)
        else ...[
          Text(
            _instruction(reading, bearing),
            textAlign: TextAlign.center,
            style: text.titleMedium?.copyWith(
              color: _isFacing ? AppColors.success : null,
            ),
          ),
          const SizedBox(height: 16),
          _AccuracyPill(
            reading: reading,
            accuracy: _isDisturbed(reading)
                ? CompassAccuracy.low
                : reading.accuracy,
          ),
          if (!_isReliable(reading))
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: _isDisturbed(reading)
                  ? const _Hint(
                      icon: AppIcons.magnet,
                      title: 'Ada gangguan magnet',
                      body:
                          'Jauhkan HP dari logam, magnet, speaker, atau casing '
                          'bermagnet, lalu tunggu sebentar.',
                    )
                  : const _Hint(
                      icon: AppIcons.infinity,
                      title: 'Kompas perlu dikalibrasi',
                      body:
                          'Gerakkan HP membentuk angka 8 beberapa kali sampai '
                          'akurasinya naik.',
                    ),
            ),
        ],
      ],
    );
  }

  String _instruction(CompassReading reading, double bearing) {
    if (!reading.isFlat) return 'Rebahkan HP agar kompas terbaca benar';
    if (_isFacing) return 'Anda sudah menghadap kiblat';
    final turn = turnBetween(_headingOf(reading), bearing);
    final side = turn > 0 ? 'kanan' : 'kiri';
    final degrees = turn.abs().round();
    return _isReliable(reading)
        ? 'Putar ke $side $degrees°'
        : 'Arah belum dapat dipastikan';
  }
}

class _AccuracyPill extends StatelessWidget {
  const _AccuracyPill({required this.reading, required this.accuracy});

  final CompassReading reading;
  final CompassAccuracy? accuracy;

  @override
  Widget build(BuildContext context) {
    final (label, color) = switch (accuracy) {
      CompassAccuracy.high => ('Tinggi', AppColors.success),
      CompassAccuracy.medium => ('Sedang', AppColors.warning),
      CompassAccuracy.low => ('Rendah', AppColors.error),
      null => ('Belum diketahui', AppColors.textSecondary),
    };
    final error = reading.errorDegrees;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(AppRadius.md),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            accuracy == CompassAccuracy.high
                ? AppIcons.checkCircleFill
                : AppIcons.info,
            size: 20,
            color: color,
          ),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              'Akurasi kompas: $label'
              '${error == null ? '' : ' (±${error.ceil()}°)'}',
              style: Theme.of(context).textTheme.labelLarge,
            ),
          ),
        ],
      ),
    );
  }
}

class _Hint extends StatelessWidget {
  const _Hint({required this.icon, required this.title, required this.body});

  final IconData icon;
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: AppColors.warning),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: text.labelLarge),
                  const SizedBox(height: 4),
                  Text(body, style: text.bodyMedium),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Searching extends StatelessWidget {
  const _Searching();

  @override
  Widget build(BuildContext context) {
    return const Column(
      children: [
        CircularProgressIndicator(),
        SizedBox(height: 16),
        Text('Mencari lokasi Anda…'),
      ],
    );
  }
}

class _LocationNeeded extends ConsumerWidget {
  const _LocationNeeded({required this.issue});

  final LocationIssue issue;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return _Message(
      icon: AppIcons.gpsFix,
      title: explainLocationIssue(issue),
      body:
          'Arah kiblat dihitung dari lokasi Anda. Perhitungannya di HP ini, '
          'dan lokasi Anda tidak dikirim ke mana pun.',
      action: FilledButton(
        onPressed: () {
          // Sepulang dari pengaturan, lokasi diperiksa ulang otomatis.
          final device = ref.read(deviceLocationProvider);
          switch (issue) {
            case LocationIssue.deniedForever:
              device.openAppSettings();
            case LocationIssue.serviceOff:
              device.openLocationSettings();
            default:
              ref.read(qiblaProvider.notifier).refresh(ask: true);
          }
        },
        child: Text(locationIssueAction(issue)),
      ),
    );
  }
}

class _Message extends StatelessWidget {
  const _Message({
    required this.icon,
    required this.title,
    required this.body,
    this.action,
  });

  final IconData icon;
  final String title;
  final String body;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;

    return Column(
      children: [
        Icon(icon, size: 48, color: AppColors.forestGreen),
        const SizedBox(height: 16),
        Text(title, textAlign: TextAlign.center, style: text.titleLarge),
        const SizedBox(height: 8),
        Text(body, textAlign: TextAlign.center, style: text.bodyMedium),
        if (action case final action?) ...[const SizedBox(height: 20), action],
      ],
    );
  }
}
