import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:salima/core/theme/app_theme.dart';
import 'package:salima/features/home/presentation/widgets/prayer_time_section.dart';
import 'package:salima/features/prayer/data/models/prayer_city.dart';
import 'package:salima/features/prayer/data/models/prayer_schedule.dart';
import 'package:salima/features/prayer/data/repositories/device_location.dart';
import 'package:salima/features/prayer/data/repositories/prayer_city_finder.dart';
import 'package:salima/features/prayer/presentation/providers/hijri_date_provider.dart';
import 'package:salima/features/prayer/presentation/providers/prayer_location_provider.dart';
import 'package:salima/features/prayer/presentation/providers/prayer_provider.dart';
import 'package:salima/features/prayer/presentation/screens/prayer_schedule_screen.dart';
import 'package:salima/features/prayer/presentation/widgets/prayer_location_notice.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support.dart';

const _makassar = (latitude: -5.1477, longitude: 119.4327);
const _jayapura = (latitude: -2.5337, longitude: 140.7181);

void main() {
  final regions = File('assets/data/prayer_regions.json').readAsStringSync();

  group('kota dari koordinat', () {
    final places = {
      'KOTA JAKARTA': (-6.1754, 106.8272, 7),
      'KOTA KEDIRI': (-7.8166, 112.0118, 7),
      // Pare, di kabupaten yang mengelilingi Kota Kediri.
      'KAB. KEDIRI': (-7.7690, 112.1960, 7),
      'KOTA SURAKARTA': (-7.5695, 110.8290, 7),
      'KOTA BANDA ACEH': (5.5536, 95.3172, 7),
      'KOTA PONTIANAK': (-0.0227, 109.3340, 7),
      'KOTA PALANGKARAYA': (-2.2096, 113.9138, 7),
      'KOTA BANJARMASIN': (-3.3194, 114.5921, 8),
      'KOTA DENPASAR': (-8.6705, 115.2126, 8),
      'KOTA MAKASSAR': (-5.1477, 119.4327, 8),
      'KOTA AMBON': (-3.6954, 128.1814, 9),
      'KOTA JAYAPURA': (-2.5337, 140.7181, 9),
      'KAB. MERAUKE': (-8.4932, 140.4018, 9),
    };

    for (final MapEntry(key: name, value: (lat, lon, offset))
        in places.entries) {
      test(name, () {
        final city = findPrayerCity(regions, (latitude: lat, longitude: lon))!;
        expect((city.name, city.utcOffset), (name, offset));
      });
    }

    test('titik di laut dekat pantai memakai wilayah terdekat', () {
      // Sekitar 10 km di utara Tanjung Priok.
      final city = findPrayerCity(regions, (latitude: -6.0, longitude: 106.88));
      expect(city?.name, 'KOTA JAKARTA');
    });

    test('di luar Indonesia', () {
      for (final at in [
        (latitude: 21.4225, longitude: 39.8262),
        (latitude: 3.1390, longitude: 101.6869),
      ]) {
        expect(findPrayerCity(regions, at), isNull);
      }
    });
  });

  test('kota bawaan ada di data wilayah', () {
    final all = (jsonDecode(regions) as Map)['regions'] as List;
    expect(
      all.map((r) => PrayerCity.fromJson(r as Map<String, dynamic>)),
      contains(PrayerCity.fallback),
    );
  });

  group('lokasi pengguna', () {
    late FakeDeviceLocation device;

    setUp(() {
      TestWidgetsFlutterBinding.ensureInitialized();
      SharedPreferences.setMockInitialValues({});
      device = FakeDeviceLocation();
    });

    ProviderContainer open() {
      final container = ProviderContainer(
        overrides: [
          deviceLocationProvider.overrideWithValue(device),
          prayerCityFinderProvider.overrideWithValue(_DirectFinder(regions)),
        ],
      );
      addTearDown(container.dispose);
      container.listen(prayerLocationProvider, (_, _) {});
      return container;
    }

    Future<void> settle() =>
        Future<void>.delayed(const Duration(milliseconds: 100));

    test('pertama dibuka: minta izin, lalu memakai kota terkini', () async {
      device.at = _makassar;
      final location = await open().read(prayerLocationProvider.future);

      expect(device.asked, [true]);
      expect(location.city.name, 'KOTA MAKASSAR');
      expect(location.isLocated, isTrue);
    });

    test('dibuka lagi di kota lain: diperbarui tanpa dialog', () async {
      device.at = _makassar;
      await open().read(prayerLocationProvider.future);

      device.at = _jayapura;
      final container = open();
      final first = await container.read(prayerLocationProvider.future);
      expect(first.city.name, 'KOTA MAKASSAR');
      await settle();

      final now = container.read(prayerLocationProvider).requireValue;
      expect(now.city.name, 'KOTA JAYAPURA');
      expect(device.asked, [true, false]);
    });

    test('ditolak: kota bawaan, dan dialog tidak muncul lagi', () async {
      device.issue = LocationIssue.denied;
      final first = await open().read(prayerLocationProvider.future);
      expect(first.city, PrayerCity.fallback);
      expect(first.isLocated, isFalse);
      expect(first.issue, LocationIssue.denied);

      await open().read(prayerLocationProvider.future);
      expect(device.asked, [true, false]);
    });

    test('kota terakhir bertahan saat lokasi HP mati', () async {
      device.at = _makassar;
      final container = open();
      await container.read(prayerLocationProvider.future);

      device.issue = LocationIssue.serviceOff;
      final now = await container
          .read(prayerLocationProvider.notifier)
          .refresh();
      expect(now.city.name, 'KOTA MAKASSAR');
      expect(now.isLocated, isTrue);
      expect(now.issue, LocationIssue.serviceOff);
    });

    testWidgets('izin diberikan lewat tombol di Home', (tester) async {
      device.issue = LocationIssue.denied;
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            deviceLocationProvider.overrideWithValue(device),
            prayerCityFinderProvider.overrideWithValue(_DirectFinder(regions)),
            todayPrayerScheduleProvider.overrideWith(_scheduleOfCity),
          ],
          child: MaterialApp(
            theme: AppTheme.light,
            home: const Scaffold(
              body: Column(
                children: [PrayerTimeSection(), PrayerLocationNotice()],
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Jadwal untuk Kota Kediri'), findsOneWidget);

      device
        ..issue = null
        ..at = _makassar;
      await tester.tap(find.text('Gunakan lokasi saya'));
      await tester.pumpAndSettle();

      expect(find.text('Kota Makassar'), findsOneWidget);
      expect(find.textContaining('Kota Kediri'), findsNothing);
    });

    testWidgets('sepulang dari pengaturan, lokasi dicoba lagi', (tester) async {
      device.issue = LocationIssue.deniedForever;
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            deviceLocationProvider.overrideWithValue(device),
            prayerCityFinderProvider.overrideWithValue(_DirectFinder(regions)),
            todayPrayerScheduleProvider.overrideWith(_scheduleOfCity),
            hijriDateProvider.overrideWith((ref) async => null),
          ],
          child: MaterialApp(
            theme: AppTheme.light,
            home: const PrayerScheduleScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Kota Kediri · WIB'), findsOneWidget);

      await tester.ensureVisible(find.text('Buka pengaturan izin'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Buka pengaturan izin'));
      expect(device.settingsOpened, 1);

      device
        ..issue = null
        ..at = _makassar;
      for (final state in [
        AppLifecycleState.inactive,
        AppLifecycleState.hidden,
        AppLifecycleState.paused,
        AppLifecycleState.hidden,
        AppLifecycleState.inactive,
        AppLifecycleState.resumed,
      ]) {
        tester.binding.handleAppLifecycleStateChanged(state);
      }
      await tester.pumpAndSettle();
      expect(
        find.text('Kota Makassar · WITA', skipOffstage: false),
        findsOneWidget,
      );
      expect(find.text('Buka pengaturan izin'), findsNothing);
    });
  });

  test('jam kota tidak bergantung zona waktu HP', () {
    final wib = nowAt(7);
    final wit = nowAt(9);
    expect(wit.difference(wib).inMinutes, closeTo(120, 1));
    expect(wib.hour, (DateTime.now().toUtc().hour + 7) % 24);
  });
}

Future<PrayerSchedule> _scheduleOfCity(Ref ref) async {
  final city = await ref.watch(
    prayerLocationProvider.selectAsync((location) => location.city),
  );
  return PrayerSchedule(
    city: city.name,
    utcOffset: city.utcOffset,
    province: '',
    date: '2026-12-29',
    dateLabel: '',
    imsak: '04:20',
    subuh: '04:30',
    terbit: '05:48',
    dhuha: '06:15',
    dzuhur: '12:08',
    ashar: '15:33',
    maghrib: '18:24',
    isya: '19:39',
  );
}

/// Tanpa isolate, yang tidak selesai di waktu tiruan testWidgets.
class _DirectFinder extends PrayerCityFinder {
  _DirectFinder(this._regions);

  final String _regions;

  @override
  Future<PrayerCity?> find(Coordinates at) async =>
      findPrayerCity(_regions, at);
}
