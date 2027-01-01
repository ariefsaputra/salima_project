import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:salima/core/network/api_client.dart';
import 'package:salima/core/storage/json_cache.dart';
import 'package:salima/core/storage/secure_store.dart';
import 'package:salima/core/theme/app_theme.dart';
import 'package:salima/features/prayer/data/models/prayer_city.dart';
import 'package:salima/features/prayer/data/models/prayer_schedule.dart';
import 'package:salima/features/prayer/data/repositories/reminder_device.dart';
import 'package:salima/features/prayer/presentation/providers/prayer_location_provider.dart';
import 'package:salima/features/prayer/presentation/providers/prayer_provider.dart';
import 'package:salima/features/prayer/presentation/providers/prayer_reminder_provider.dart';
import 'package:salima/features/prayer/presentation/widgets/prayer_reminder_card.dart';
import 'package:salima/features/profile/profile_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support.dart';

const _makassar = PrayerCity(id: 'mks', name: 'KOTA MAKASSAR', utcOffset: 8);

void main() {
  group('rencana pengingat', () {
    final days = PrayerSchedule.listFromJson(_monthJson(2026, 12));

    List<PrayerReminder> plan(PrayerCity city, DateTime now, int hours) =>
        planReminders(
          days,
          city,
          now: now,
          until: now.add(Duration(hours: hours)),
        );

    test('hanya lima salat wajib yang belum masuk', () {
      // 12:00 WIB, tepat setelah Dzuhur 11:40.
      final reminders = plan(
        PrayerCity.fallback,
        DateTime.utc(2026, 12, 29, 5),
        24,
      );
      expect(reminders.map((r) => r.name), [
        'Ashar',
        'Maghrib',
        'Isya',
        'Subuh',
        'Dzuhur',
      ]);
      expect(reminders.first.at, DateTime.utc(2026, 12, 29, 8, 5));
      expect(reminders.first.detail, 'Pukul 15:05 WIB di Kota Kediri');
      // Subuh 03:50 WIB masih tanggal sebelumnya di UTC.
      expect(reminders[3].at, DateTime.utc(2026, 12, 29, 20, 50));
    });

    test('jam mengikuti zona waktu kota', () {
      final reminder = plan(_makassar, DateTime.utc(2026, 12, 29, 5), 24).first;
      expect(reminder.at, DateTime.utc(2026, 12, 29, 7, 5));
      expect(reminder.detail, 'Pukul 15:05 WITA di Kota Makassar');
    });

    test('jam yang tidak dikirim server dilewati', () {
      final broken = PrayerSchedule.listFromJson({
        'status': true,
        'data': {
          'jadwal': {
            '2026-12-30': {'subuh': '03:50'},
          },
        },
      });
      final reminders = planReminders(
        broken,
        PrayerCity.fallback,
        now: DateTime.utc(2026, 12, 29),
        until: DateTime.utc(2027),
      );
      expect(reminders.map((r) => r.name), ['Subuh']);
    });
  });

  group('pemasangan', () {
    late FakeReminderDevice device;
    late _MonthServer server;
    late MemoryCache cache;

    setUp(() {
      TestWidgetsFlutterBinding.ensureInitialized();
      SharedPreferences.setMockInitialValues({});
      device = FakeReminderDevice();
      server = _MonthServer();
      cache = MemoryCache();
    });

    List<dynamic> overrides() => [
      reminderDeviceProvider.overrideWithValue(device),
      jsonCacheProvider.overrideWithValue(cache),
      deviceLocationProvider.overrideWithValue(FakeDeviceLocation()),
      dioProvider.overrideWithValue(Dio()..httpClientAdapter = server),
    ];

    Future<ProviderContainer> open() async {
      final container = ProviderContainer(overrides: overrides().cast());
      addTearDown(container.dispose);
      container.listen(prayerReminderProvider, (_, _) {});
      await container.read(prayerReminderProvider.future);
      await pumpEventQueue();
      return container;
    }

    test('menyala sejak awal, untuk 30 hari ke depan', () async {
      await open();
      final reminders = device.installed!;
      expect(reminders.length, inInclusiveRange(149, 151));
      expect(
        reminders.last.at.difference(DateTime.now()).inDays,
        inInclusiveRange(29, 30),
      );
      expect(device.asked, 0);
    });

    test('jadwal yang tersimpan dipakai saat offline', () async {
      await open();
      final requests = server.requests.length;
      device.installed = null;
      server.offline = true;

      await open();
      expect(device.installed, isNotEmpty);
      expect(server.requests.length, requests);
    });

    test('pengingat lama dibiarkan jika jadwal tidak dapat diunduh', () async {
      server.offline = true;
      await open();
      expect(device.installed, isNull);
    });

    test('dimatikan, lalu tetap mati saat aplikasi dibuka lagi', () async {
      final container = await open();
      await container.read(prayerReminderProvider.notifier).setEnabled(false);
      expect(device.installed, isEmpty);

      final again = await open();
      expect(again.read(prayerReminderProvider).value!.enabled, isFalse);
      expect(device.installed, isEmpty);
    });

    test('dimatikan selama jadwal masih diunduh', () async {
      final container = ProviderContainer(overrides: overrides().cast());
      addTearDown(container.dispose);
      container.listen(prayerReminderProvider, (_, _) {});
      await container.read(prayerReminderProvider.future);
      await container.read(prayerReminderProvider.notifier).setEnabled(false);
      await pumpEventQueue();
      expect(server.requests, isNotEmpty);
      expect(device.installed, isEmpty);
    });

    test('izin notifikasi hanya diminta sekali', () async {
      device.granted = (notifications: false, exact: true, autostart: null);
      await open();
      await open();
      expect(device.asked, 1);
    });

    testWidgets('kartu menjelaskan izin yang kurang', (tester) async {
      device.granted = (notifications: false, exact: false, autostart: null);
      await tester.pumpWidget(
        ProviderScope(
          overrides: overrides().cast(),
          child: MaterialApp(
            theme: AppTheme.light,
            home: const Scaffold(body: PrayerReminderCard()),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Buka pengaturan notifikasi'));
      expect(device.opened, ['notifications']);

      // Izin diberikan di pengaturan HP, lalu pengguna kembali.
      device.granted = (notifications: true, exact: false, autostart: null);
      for (final state in [
        AppLifecycleState.inactive,
        AppLifecycleState.resumed,
      ]) {
        tester.binding.handleAppLifecycleStateChanged(state);
      }
      await tester.pumpAndSettle();
      await tester.tap(find.text('Izinkan alarm'));
      expect(device.opened, ['notifications', 'alarm']);

      device.granted = (notifications: true, exact: true, autostart: false);
      for (final state in [
        AppLifecycleState.inactive,
        AppLifecycleState.resumed,
      ]) {
        tester.binding.handleAppLifecycleStateChanged(state);
      }
      await tester.pumpAndSettle();
      await tester.tap(find.text('Nyalakan "Mulai otomatis"'));
      expect(device.opened, ['notifications', 'alarm', 'autostart']);

      await tester.tap(find.byType(Switch));
      await tester.pumpAndSettle();
      expect(device.installed, isEmpty);
      expect(find.textContaining('Mulai otomatis'), findsNothing);
    });

    testWidgets('diatur dari Profil, menu Pengaturan', (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            ...overrides(),
            apiClientProvider.overrideWithValue(FakeBackend().client),
            secureStoreProvider.overrideWithValue(MemorySecureStore()),
          ].cast(),
          child: MaterialApp(
            theme: AppTheme.light,
            home: const ProfileScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Pengaturan'));
      await tester.pumpAndSettle();
      expect(device.installed, isNotEmpty);
      await tester.tap(find.byType(Switch));
      await tester.pumpAndSettle();
      expect(device.installed, isEmpty);
    });

    testWidgets('bantuan untuk HP yang menghentikan aplikasi', (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: overrides().cast(),
          child: MaterialApp(
            theme: AppTheme.light,
            home: const Scaffold(body: PrayerReminderCard()),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Pengingat tidak muncul?'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Buka pengaturan'));
      await tester.pumpAndSettle();
      expect(device.opened, ['app']);
    });
  });
}

class FakeReminderDevice extends ReminderDevice {
  ReminderPermissions? granted = (
    notifications: true,
    exact: true,
    autostart: null,
  );
  List<PrayerReminder>? installed;
  int asked = 0;
  final opened = <String>[];

  @override
  Future<ReminderPermissions?> permissions() async => granted;

  @override
  Future<void> replace(List<PrayerReminder> reminders) async =>
      installed = reminders;

  @override
  Future<void> askNotifications() async => asked++;

  @override
  Future<void> openNotificationSettings() async => opened.add('notifications');

  @override
  Future<void> openAlarmSettings() async => opened.add('alarm');

  @override
  Future<void> openAutostartSettings() async => opened.add('autostart');

  @override
  Future<void> openAppSettings() async => opened.add('app');
}

/// Bentuk jawaban MyQuran untuk satu bulan.
Map<String, dynamic> _monthJson(int year, int month) => {
  'status': true,
  'data': {
    'kabko': 'KOTA KEDIRI',
    'prov': 'JAWA TIMUR',
    'jadwal': {
      for (var day = 1; day <= DateTime(year, month + 1, 0).day; day++)
        '$year-${'$month'.padLeft(2, '0')}-${'$day'.padLeft(2, '0')}': {
          'imsak': '03:40',
          'subuh': '03:50',
          'terbit': '05:15',
          'dhuha': '05:45',
          'dzuhur': '11:40',
          'ashar': '15:05',
          'maghrib': '17:55',
          'isya': '19:10',
        },
    },
  },
};

class _MonthServer implements HttpClientAdapter {
  final requests = <String>[];
  bool offline = false;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<List<int>>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    if (offline) {
      throw DioException.connectionError(
        requestOptions: options,
        reason: 'offline',
      );
    }
    requests.add(options.path);
    final [year, month] = options.path
        .split('/')
        .last
        .split('-')
        .map(int.parse)
        .toList();
    return ResponseBody.fromString(
      jsonEncode(_monthJson(year, month)),
      200,
      headers: {
        'content-type': ['application/json'],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}
