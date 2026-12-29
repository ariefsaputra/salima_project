import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../prayer/data/repositories/device_location.dart';
import '../prayer/presentation/providers/prayer_location_provider.dart';
import 'data/device_compass.dart';
import 'data/qibla_direction.dart';

final deviceCompassProvider = Provider<DeviceCompass>((ref) => DeviceCompass());

/// Arah kiblat dari satu lokasi, atau alasan lokasinya tidak diketahui.
class QiblaState {
  const QiblaState.found({
    required double this.bearing,
    required this.distance,
    required this.field,
  }) : issue = null;

  const QiblaState.failed(LocationIssue this.issue)
    : bearing = null,
      distance = 0,
      field = null;

  /// Derajat dari utara sejati.
  final double? bearing;

  /// Kilometer ke Ka'bah.
  final double distance;

  final MagneticField? field;
  final LocationIssue? issue;

  /// Lokasi perkiraan dapat meleset beberapa kilometer. Sedekat ini dengan
  /// Ka'bah, arahnya ikut meleset lebih dari lima derajat.
  bool get isTooClose => distance < 30;
}

/// Dialog izin hanya muncul lewat [QiblaNotifier.refresh] dari tombol.
final qiblaProvider =
    AsyncNotifierProvider.autoDispose<QiblaNotifier, QiblaState>(
      QiblaNotifier.new,
    );

class QiblaNotifier extends AsyncNotifier<QiblaState> {
  bool _running = false;

  @override
  Future<QiblaState> build() {
    final lifecycle = AppLifecycleListener(
      onResume: () {
        // Pengguna mungkin baru kembali dari pengaturan izin atau GPS.
        if (state.value?.issue != null) unawaited(refresh());
      },
    );
    ref.onDispose(lifecycle.dispose);
    return _locate(ask: false);
  }

  Future<void> refresh({bool ask = false}) async {
    // Dialog izin juga memicu resume, saat pencariannya masih berjalan.
    if (_running) return;
    final previous = state.value?.issue;
    if (ask) state = const AsyncLoading();

    var result = await _locate(ask: ask);
    // Tanpa dialog, Android tidak membedakan "ditolak" dan "ditolak selamanya".
    if (!ask &&
        result.issue == LocationIssue.denied &&
        previous == LocationIssue.deniedForever) {
      result = const QiblaState.failed(LocationIssue.deniedForever);
    }
    if (ref.mounted) state = AsyncData(result);
  }

  Future<QiblaState> _locate({required bool ask}) async {
    final device = ref.read(deviceLocationProvider);
    final compass = ref.read(deviceCompassProvider);
    _running = true;
    try {
      final at = await device.current(ask: ask);
      return QiblaState.found(
        bearing: qiblaBearing(at),
        distance: distanceToKaaba(at),
        field: await compass.fieldAt(at),
      );
    } on LocationException catch (error) {
      return QiblaState.failed(error.issue);
    } catch (error) {
      debugPrint('Arah kiblat gagal dihitung: $error');
      return const QiblaState.failed(LocationIssue.unavailable);
    } finally {
      _running = false;
    }
  }
}

/// Null jika HP tidak punya sensor kompas.
final compassReadingProvider = StreamProvider.autoDispose<CompassReading?>((
  ref,
) async* {
  final compass = ref.watch(deviceCompassProvider);
  if (await compass.isAvailable()) {
    yield* compass.readings();
  } else {
    yield null;
  }
}, retry: (_, _) => null);
