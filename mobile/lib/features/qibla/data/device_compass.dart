import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../../prayer/data/repositories/prayer_city_finder.dart'
    show Coordinates;

enum CompassAccuracy { low, medium, high }

/// Satu pembacaan sensor. Arahnya dari utara magnetik, bukan utara sejati.
class CompassReading {
  const CompassReading({
    required this.heading,
    this.tilt = 0,
    this.errorDegrees,
    this.sensorStatus,
    this.fieldStrength,
  });

  /// Arah sisi atas layar, dalam derajat dari utara magnetik.
  final double heading;

  /// Kemiringan layar: 0 saat HP rebah menghadap ke atas, 90 saat tegak.
  final double tilt;

  /// Perkiraan kesalahan arah dari sensor. Tidak semua HP melaporkannya.
  final double? errorDegrees;

  /// Status kalibrasi magnetometer dari Android, 0 (tidak andal) sampai 3.
  final int? sensorStatus;

  /// Kuat medan magnet yang terukur, dalam mikrotesla.
  final double? fieldStrength;

  factory CompassReading.fromMap(Map<Object?, Object?> map) => CompassReading(
    heading: map['heading']! as double,
    tilt: map['tilt']! as double,
    errorDegrees: map['error'] as double?,
    sensorStatus: map['status'] as int?,
    fieldStrength: map['field'] as double?,
  );

  bool get isFlat => tilt <= 50;

  /// Penilaian terburuk dari status kalibrasi dan perkiraan kesalahan. Null
  /// jika sensor belum melaporkan keduanya.
  CompassAccuracy? get accuracy {
    final status = switch (sensorStatus) {
      null => null,
      3 => CompassAccuracy.high,
      2 => CompassAccuracy.medium,
      _ => CompassAccuracy.low,
    };
    final error = switch (errorDegrees) {
      null => null,
      <= 15 => CompassAccuracy.high,
      <= 30.5 => CompassAccuracy.medium,
      _ => CompassAccuracy.low,
    };
    if (status == null || error == null) return status ?? error;
    return status.index < error.index ? status : error;
  }
}

/// Medan magnet bumi di suatu tempat, dari model WMM bawaan Android.
class MagneticField {
  const MagneticField({required this.declination, required this.strength});

  /// Selisih utara magnetik dari utara sejati, positif ke timur.
  final double declination;

  /// Dalam mikrotesla.
  final double strength;

  /// Apakah medan [measured] terlalu jauh dari medan bumi, misalnya karena
  /// logam atau magnet di dekat HP.
  bool isDisturbed(double? measured) =>
      measured != null && (measured / strength - 1).abs() > 0.35;
}

/// Sensor kompas HP lewat `CompassPlugin.kt`.
class DeviceCompass {
  static const _methods = MethodChannel('salima/compass');
  static const _events = EventChannel('salima/compass/readings');

  /// False juga di platform selain Android, yang belum didukung.
  Future<bool> isAvailable() async {
    try {
      return await _methods.invokeMethod<bool>('isAvailable') ?? false;
    } on MissingPluginException {
      return false;
    }
  }

  /// Dihitung di HP. Null jika platformnya tidak didukung.
  Future<MagneticField?> fieldAt(Coordinates at) async {
    try {
      final field = await _methods.invokeMapMethod<String, double>(
        'magneticField',
        {'latitude': at.latitude, 'longitude': at.longitude},
      );
      return MagneticField(
        declination: field!['declination']!,
        strength: field['strength']!,
      );
    } on MissingPluginException {
      return null;
    }
  }

  /// Memakai motor getar langsung. `HapticFeedback` ikut mati jika pengguna
  /// mematikan getar sentuhan di pengaturan HP.
  Future<void> vibrate() async {
    try {
      await _methods.invokeMethod<void>('vibrate');
    } on MissingPluginException {
      // Platform ini juga belum punya kompas.
    }
  }

  /// Sensor berhenti selama aplikasi tidak terlihat, agar hemat baterai.
  Stream<CompassReading> readings() {
    late final StreamController<CompassReading> controller;
    late final AppLifecycleListener lifecycle;
    StreamSubscription<Object?>? sensor;

    void start() => sensor ??= _events.receiveBroadcastStream().listen(
      (event) => controller.add(
        CompassReading.fromMap(event as Map<Object?, Object?>),
      ),
      onError: controller.addError,
    );
    Future<void> stop() async {
      final running = sensor;
      sensor = null;
      await running?.cancel();
    }

    controller = StreamController(
      onListen: () {
        lifecycle = AppLifecycleListener(onHide: stop, onShow: start);
        start();
      },
      onCancel: () {
        lifecycle.dispose();
        return stop();
      },
    );
    return controller.stream;
  }
}
