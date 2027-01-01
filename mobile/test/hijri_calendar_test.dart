import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:salima/core/theme/app_theme.dart';
import 'package:salima/features/hijri/hijri_calendar.dart';
import 'package:salima/features/hijri/hijri_calendar_screen.dart';

void main() {
  final calendar = HijriCalendar.fromJson(
    jsonDecode(File('assets/data/hijri_calendar.json').readAsStringSync())
        as Map<String, dynamic>,
  );

  Future<void> pump(WidgetTester tester, DateTime today) async {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 2.75;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        key: UniqueKey(),
        overrides: [
          hijriCalendarProvider.overrideWith((ref) async => calendar),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          home: HijriCalendarScreen(today: today),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  test('tanggal sama dengan ketetapan pemerintah', () {
    for (final (date, label) in [
      (DateTime(2026, 2, 18), '30 Syakban 1447 H'),
      (DateTime(2026, 2, 19), '1 Ramadan 1447 H'),
      (DateTime(2027, 1, 5), '27 Rajab 1448 H'),
      (DateTime(2027, 3, 9), '30 Ramadan 1448 H'),
      (DateTime(2027, 3, 10, 23, 59), '1 Syawal 1448 H'),
      (DateTime(2027, 5, 17), '10 Zulhijah 1448 H'),
      (DateTime(2027, 6, 6), '1 Muharam 1449 H'),
      (DateTime(2027, 8, 15), '12 Rabiulawal 1449 H'),
    ]) {
      expect(calendar.label(date), label);
    }
  });

  test('di luar rentang data', () {
    expect(calendar.label(DateTime(2020)), isNull);
    expect(calendar.label(DateTime(2050)), isNull);
  });

  test('perayaan hanya dua hari raya', () {
    expect(
      [
        for (final event in calendar.events)
          if (event.kind == HijriEventKind.raya) event.title,
      ],
      ['Idul Fitri', 'Idul Adha'],
    );
  });

  test('daftar bulan urut menurut tanggal', () {
    final zulhijah = calendar.months.firstWhere((month) => month.month == 12);
    expect(
      [for (final event in calendar.eventsIn(zulhijah)) event.title],
      ['Puasa Arafah', 'Idul Adha', 'Hari Tasyrik', 'Puasa tiga hari'],
    );
  });

  test('puasa tidak pernah jatuh di hari yang dilarang', () {
    for (final month in calendar.months) {
      final events = calendar.eventsIn(month);
      final days = [for (final event in events) ...event.days];
      expect(days.toSet(), hasLength(days.length), reason: month.label);
    }
  });

  test('setiap keterangan bersandar pada hadis sahih Bukhari atau Muslim', () {
    for (final event in calendar.events) {
      expect(event.hadiths, isNotEmpty, reason: event.title);
      expect(event.days.isEmpty, event.when != null, reason: event.title);
      for (final hadith in event.hadiths) {
        expect(['Sahih', 'Hadis sahih'], contains(hadith.grade));
        expect(
          hadith.attribution,
          matches(RegExp("Bukhari|Muslim|Muttafaq 'alaih")),
        );
      }
    }
  });

  testWidgets('hari ini, lalu pindah bulan dan kembali', (tester) async {
    await pump(tester, DateTime(2027, 1, 1));
    expect(find.text('Rajab 1448 H'), findsOneWidget);
    expect(find.text('Desember 2026 – Januari 2027'), findsOneWidget);
    expect(find.text('23 Rajab 1448 H'), findsOneWidget);
    expect(find.text('Jumat, 1 Januari 2027'), findsOneWidget);
    expect(find.text('Kembali ke hari ini'), findsNothing);

    await tester.tap(find.byTooltip('Bulan berikutnya'));
    await tester.pumpAndSettle();
    expect(find.text('Syakban 1448 H'), findsOneWidget);
    expect(find.text('Puasa di bulan Syakban'), findsOneWidget);

    await tester.fling(
      find.text('Syakban 1448 H'),
      const Offset(-300, 0),
      1000,
    );
    await tester.pumpAndSettle();
    expect(find.text('Ramadan 1448 H'), findsOneWidget);
    expect(find.text('Perkiraan, menunggu sidang isbat'), findsOneWidget);
    expect(find.text('Puasa tiga hari'), findsNothing);

    await tester.tap(find.text('Kembali ke hari ini'));
    await tester.pumpAndSettle();
    expect(find.text('23 Rajab 1448 H'), findsOneWidget);
  });

  testWidgets('tanggal puasa dan hadisnya', (tester) async {
    await pump(tester, DateTime(2027, 6, 10));
    await tester.tap(find.bySemanticsLabel('10, 15 Juni 2027, Puasa Asyura'));
    await tester.pumpAndSettle();
    expect(find.text('Selasa, 15 Juni 2027'), findsOneWidget);

    await tester.scrollUntilVisible(find.text('HR. Muslim'), 200);
    await tester.ensureVisible(find.text('HR. Muslim'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('HR. Muslim'));
    await tester.pumpAndSettle();
    // Belum ada terjemahannya, jadi tautannya ke halaman Arab.
    await tester.scrollUntilVisible(
      find.text('Sumber: hadeethenc.com/ar/browse/hadith/65874'),
      200,
      // Teks sumber yang dapat disalin juga Scrollable.
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.textContaining('belum menyediakan terjemahan'), findsOneWidget);
  });

  testWidgets('semua bulan muat di layar kecil dengan huruf besar', (
    tester,
  ) async {
    // Dua belas bulan, jadi setiap isi daftarnya tampil sekali.
    for (final month in calendar.months.skip(12).take(12)) {
      await pump(tester, month.start);
      tester.view.physicalSize = const Size(640, 1136);
      tester.view.devicePixelRatio = 2;
      tester.platformDispatcher.textScaleFactorTestValue = 1.5;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.textContaining('Dihitung dengan kriteria'),
        300,
      );
      expect(tester.takeException(), isNull, reason: month.label);
    }
  });

  testWidgets('data yang sudah habis tetap dapat dibuka', (tester) async {
    await pump(tester, DateTime(2050));
    expect(find.text(calendar.months.last.label), findsOneWidget);
    expect(find.text('Kembali ke hari ini'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
