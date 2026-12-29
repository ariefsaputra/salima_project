import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:salima/core/theme/app_theme.dart';
import 'package:salima/features/prayer/data/repositories/device_location.dart';
import 'package:salima/features/prayer/data/repositories/prayer_city_finder.dart';
import 'package:salima/features/prayer/presentation/providers/prayer_location_provider.dart';
import 'package:salima/features/qibla/data/device_compass.dart';
import 'package:salima/features/qibla/data/qibla_direction.dart';
import 'package:salima/features/qibla/qibla_provider.dart';
import 'package:salima/features/qibla/qibla_screen.dart';
import 'package:salima/features/qibla/widgets/qibla_dial.dart';

import 'support.dart';

const _jakarta = (latitude: -6.1754, longitude: 106.8272);

void main() {
  test('arah kiblat cocok dengan hitungan geodesik WGS84', () {
    // Azimut dari GeographicLib 2, model bumi elipsoid.
    final places = {
      'Jakarta': (_jakarta, 295.02),
      'Kediri': ((latitude: -7.8166, longitude: 112.0118), 294.20),
      'Banda Aceh': ((latitude: 5.5536, longitude: 95.3172), 292.07),
      'Jayapura': ((latitude: -2.5337, longitude: 140.7181), 291.28),
      'London': ((latitude: 51.5074, longitude: -0.1278), 118.87),
      'New York': ((latitude: 40.7128, longitude: -74.006), 58.40),
      'Cape Town': ((latitude: -33.9249, longitude: 18.4241), 23.47),
      'Jeddah': ((latitude: 21.4858, longitude: 39.1925), 95.97),
    };
    for (final MapEntry(key: name, value: (at, expected)) in places.entries) {
      expect(qiblaBearing(at), closeTo(expected, 0.25), reason: name);
    }
    expect(distanceToKaaba(_jakarta), closeTo(7919, 30));
  });

  test('putaran terpendek melewati utara', () {
    expect(turnBetween(350, 10), 20);
    expect(turnBetween(10, 350), -20);
    expect(turnBetween(725, 0), -5);
    expect(directionName(295), 'Barat Laut');
    expect(directionName(359), 'Utara');
  });

  test('akurasi memakai penilaian terburuk', () {
    CompassAccuracy? of({int? status, double? error}) => CompassReading(
      heading: 0,
      sensorStatus: status,
      errorDegrees: error,
    ).accuracy;

    expect(of(status: 3, error: 5), CompassAccuracy.high);
    expect(of(status: 3, error: 30), CompassAccuracy.medium);
    expect(of(status: 0, error: 5), CompassAccuracy.low);
    expect(of(status: 3), CompassAccuracy.high);
    expect(of(), isNull);
  });

  group('layar', () {
    late FakeDeviceLocation device;
    late _FakeCompass compass;

    setUp(() {
      device = FakeDeviceLocation()..at = _jakarta;
      compass = _FakeCompass();
    });

    Future<void> open(WidgetTester tester) async {
      tester.view.physicalSize = const Size(1080, 2340);
      tester.view.devicePixelRatio = 2.75;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            deviceLocationProvider.overrideWithValue(device),
            deviceCompassProvider.overrideWithValue(compass),
          ],
          child: MaterialApp(theme: AppTheme.light, home: const QiblaScreen()),
        ),
      );
      await tester.pumpAndSettle();
    }

    Future<void> read(WidgetTester tester, CompassReading reading) async {
      compass.sensor.add(reading);
      await tester.pumpAndSettle();
    }

    QiblaDial dial(WidgetTester tester) =>
        tester.widget(find.byType(QiblaDial));

    testWidgets('utara magnetik dikoreksi ke utara sejati', (tester) async {
      await open(tester);
      expect(find.text('295° Barat Laut'), findsOneWidget);
      // Jarum belum tampil sebelum sensor terbaca.
      expect(find.text('Membaca kompas…'), findsOneWidget);
      expect(dial(tester).bearing, isNull);

      // Deklinasi tiruan 10° ke timur: 275,15° magnetik = 285,15° sejati.
      await read(
        tester,
        const CompassReading(heading: 275.15, sensorStatus: 3),
      );
      expect(dial(tester).heading, closeTo(285.15, 0.001));
      expect(find.text('Putar ke kanan 10°'), findsOneWidget);

      await read(tester, const CompassReading(heading: 285, sensorStatus: 3));
      expect(find.text('Anda sudah menghadap kiblat'), findsOneWidget);
      expect(dial(tester).isFacing, isTrue);

      await read(
        tester,
        const CompassReading(heading: 305.15, sensorStatus: 3),
      );
      expect(find.text('Putar ke kiri 20°'), findsOneWidget);
    });

    testWidgets('bergetar sekali saat pas menghadap kiblat', (tester) async {
      await open(tester);
      Future<void> face(double heading, {int status = 3}) =>
          read(tester, CompassReading(heading: heading, sensorStatus: status));

      await face(250);
      await face(285, status: 0);
      expect(compass.vibrations, 0);

      await face(285);
      expect(compass.vibrations, 1);

      // Goyangan kecil atau gangguan sesaat tidak menggetarkan HP lagi.
      await face(286);
      await face(292);
      await face(285, status: 0);
      await face(285);
      expect(compass.vibrations, 1);

      await face(250);
      await face(285);
      expect(compass.vibrations, 2);
    });

    testWidgets('pembacaan yang meragukan tidak dinyatakan tepat', (
      tester,
    ) async {
      await open(tester);

      await read(tester, const CompassReading(heading: 285, sensorStatus: 0));
      expect(find.text('Kompas perlu dikalibrasi'), findsOneWidget);
      expect(dial(tester).isFacing, isFalse);

      await read(
        tester,
        const CompassReading(heading: 285, sensorStatus: 3, fieldStrength: 90),
      );
      expect(find.text('Ada gangguan magnet'), findsOneWidget);
      expect(find.textContaining('Rendah'), findsOneWidget);
      expect(dial(tester).isFacing, isFalse);

      await read(
        tester,
        const CompassReading(heading: 285, sensorStatus: 3, tilt: 80),
      );
      expect(find.textContaining('Rebahkan HP'), findsOneWidget);
      expect(dial(tester).isFacing, isFalse);
    });

    testWidgets('HP tanpa sensor kompas', (tester) async {
      compass.available = false;
      await open(tester);
      expect(find.text('295° Barat Laut'), findsOneWidget);
      expect(find.textContaining('di angka 285°'), findsOneWidget);
      expect(dial(tester).bearing, isNull);
    });

    testWidgets('sensor gagal dimulai', (tester) async {
      await open(tester);
      compass.sensor.addError(PlatformException(code: 'unavailable'));
      await tester.pumpAndSettle();
      expect(find.text('Kompas HP tidak dapat dipakai'), findsOneWidget);
    });

    testWidgets('izin lokasi diminta hanya lewat tombol', (tester) async {
      device.issue = LocationIssue.denied;
      await open(tester);
      expect(device.asked, [false]);
      expect(find.byType(QiblaDial), findsNothing);

      device.issue = null;
      await tester.tap(find.text('Gunakan lokasi saya'));
      await tester.pumpAndSettle();
      expect(device.asked, [false, true]);
      expect(find.text('295° Barat Laut'), findsOneWidget);
    });

    testWidgets('lokasi HP mati, lalu dinyalakan', (tester) async {
      device.issue = LocationIssue.serviceOff;
      await open(tester);
      await tester.tap(find.text('Nyalakan lokasi'));
      expect(device.settingsOpened, 1);

      device.issue = null;
      for (final state in [
        AppLifecycleState.inactive,
        AppLifecycleState.hidden,
        AppLifecycleState.inactive,
        AppLifecycleState.resumed,
      ]) {
        tester.binding.handleAppLifecycleStateChanged(state);
      }
      await tester.pumpAndSettle();
      expect(find.text('295° Barat Laut'), findsOneWidget);
    });

    testWidgets('terlalu dekat dengan Ka\'bah', (tester) async {
      device.at = (latitude: 21.40, longitude: 39.85);
      await open(tester);
      expect(find.text('Anda sudah dekat Ka\'bah'), findsOneWidget);
      expect(find.byType(QiblaDial), findsNothing);
    });

    testWidgets('muat di layar kecil dengan huruf besar', (tester) async {
      await open(tester);
      tester.view.physicalSize = const Size(640, 1136);
      tester.view.devicePixelRatio = 2;
      tester.platformDispatcher.textScaleFactorTestValue = 1.5;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await read(
        tester,
        const CompassReading(heading: 0, sensorStatus: 0, errorDegrees: 60),
      );
      expect(tester.takeException(), isNull);
    });
  });

  testWidgets('sensor berhenti selama aplikasi tersembunyi', (tester) async {
    final calls = <String>[];
    const codec = StandardMethodCodec();
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMessageHandler('salima/compass/readings', (data) async {
      calls.add(codec.decodeMethodCall(data).method);
      return codec.encodeSuccessEnvelope(null);
    });

    final readings = <CompassReading>[];
    final subscription = DeviceCompass().readings().listen(readings.add);
    await tester.pump();
    await messenger.handlePlatformMessage(
      'salima/compass/readings',
      codec.encodeSuccessEnvelope({
        'heading': 12.5,
        'tilt': 3.0,
        'error': null,
        'status': 3,
        'field': 45.0,
      }),
      (_) {},
    );
    await tester.pump();
    expect(readings.single.heading, 12.5);
    expect(readings.single.accuracy, CompassAccuracy.high);

    for (final state in [
      AppLifecycleState.resumed,
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(state);
    }
    await tester.pump();
    expect(calls, ['listen', 'cancel']);

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump();
    expect(calls, ['listen', 'cancel', 'listen']);

    unawaited(subscription.cancel());
    await tester.pump();
    expect(calls.last, 'cancel');
  });
}

class _FakeCompass extends DeviceCompass {
  final sensor = StreamController<CompassReading>.broadcast();
  bool available = true;
  int vibrations = 0;

  @override
  Future<void> vibrate() async => vibrations++;

  @override
  Future<bool> isAvailable() async => available;

  @override
  Future<MagneticField?> fieldAt(Coordinates at) async =>
      const MagneticField(declination: 10, strength: 45);

  @override
  Stream<CompassReading> readings() => sensor.stream;
}
