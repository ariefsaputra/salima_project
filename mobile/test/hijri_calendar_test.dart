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
      [
        'Puasa Arafah',
        'Idul Adha',
        'Hari Tasyrik',
        'Puasa Ayyamul Bidh',
        'Puasa Senin dan Kamis',
        'Puasa tiga hari',
      ],
    );
  });

  test('puasa tidak pernah jatuh di hari yang dilarang', () {
    for (final month in calendar.months) {
      for (var day = 1; day <= month.length; day++) {
        final events = calendar.eventsOn(month, day);
        final forbidden =
            (month.month == 10 && day == 1) ||
            (month.month == 12 && day >= 10 && day <= 13);
        expect(
          events.any((event) => event.forbidsFasting),
          forbidden,
          reason: '$day ${month.label}',
        );
        if (forbidden) expect(events, hasLength(1));
        // Ramadan sudah puasa wajib, jadi tidak ada tanda puasa sunnah.
        if (month.month == 9) expect(events, isEmpty);
      }
    }
  });

  test('Ayyamul Bidh di Zulhijah tanpa hari Tasyrik', () {
    final bidh = calendar.events.firstWhere((e) => e.days.contains(14));
    List<int> days(int month) => calendar.daysOf(
      bidh,
      calendar.months.firstWhere((item) => item.month == month),
    );
    expect(days(7), [13, 14, 15]);
    expect(days(12), [14, 15]);
    expect(days(9), isEmpty);
  });

  test('setiap keterangan bersandar pada hadis sahih Bukhari atau Muslim', () {
    for (final event in calendar.events) {
      expect(event.hadiths, isNotEmpty, reason: event.title);
      expect(event.days.isEmpty, event.when != null, reason: event.title);
      for (final hadith in event.hadiths) {
        expect(['Sahih', 'Hadis sahih'], contains(hadith.grade));
        // Dua puasa ini disetujui Arief walau di luar Bukhari dan Muslim.
        if (['10108', '6183'].contains(hadith.id)) continue;
        expect(
          hadith.attribution,
          matches(RegExp("Bukhari|Muslim|Muttafaq 'alaih")),
          reason: hadith.id,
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
    expect(find.textContaining('Puasa Ayyamul Bidh ·'), findsOneWidget);

    await tester.fling(
      find.text('Syakban 1448 H'),
      const Offset(-300, 0),
      1000,
    );
    await tester.pumpAndSettle();
    expect(find.text('Ramadan 1448 H'), findsOneWidget);
    expect(find.text('Perkiraan, menunggu sidang isbat'), findsOneWidget);
    expect(find.textContaining('Puasa Ayyamul Bidh ·'), findsNothing);

    await tester.tap(find.text('Kembali ke hari ini'));
    await tester.pumpAndSettle();
    expect(find.text('23 Rajab 1448 H'), findsOneWidget);
  });

  testWidgets('tanggal puasa dan hadisnya', (tester) async {
    await pump(tester, DateTime(2027, 6, 10));
    await tester.tap(find.bySemanticsLabel('10, 15 Juni 2027, Puasa Asyura'));
    await tester.pumpAndSettle();
    expect(find.text('Selasa, 15 Juni 2027'), findsOneWidget);

    // Tanggal 2 Muharam, 2 Juli, nomor di tanggal 10, dan catatan kakinya.
    expect(find.text('2'), findsNWidgets(4));
    // Senin yang juga Tasu'a menunjuk dua catatan.
    expect(find.text('1,4'), findsOneWidget);
    final note = find.textContaining('Puasa Asyura · Selasa, 15 Juni 2027.');
    await tester.ensureVisible(note);
    await tester.pumpAndSettle();
    await tester.tap(note);
    await tester.pumpAndSettle();
    expect(find.text("Muttafaq 'alaih"), findsOneWidget);
    // Belum ada terjemahannya, jadi tautannya ke halaman Arab.
    expect(
      find.text('Sumber: hadeethenc.com/ar/browse/hadith/65874'),
      findsOneWidget,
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
