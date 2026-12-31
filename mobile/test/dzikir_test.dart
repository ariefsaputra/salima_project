import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:salima/core/network/api_client.dart';
import 'package:salima/core/storage/json_cache.dart';
import 'package:salima/core/theme/app_theme.dart';
import 'package:salima/features/dzikir/data/dzikir.dart';
import 'package:salima/features/dzikir/presentation/dzikir_provider.dart';
import 'package:salima/features/dzikir/presentation/dzikir_screen.dart';
import 'package:salima/features/dzikir/presentation/reading_screen.dart';
import 'package:salima/features/dzikir/presentation/tasbih_screen.dart';
import 'package:salima/features/quran/data/models/quran_ayah.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support.dart';

void main() {
  final collections = DzikirCollection.listFromJson(
    jsonDecode(File('assets/data/dzikir.json').readAsStringSync())
        as Map<String, dynamic>,
  );
  final readings = [for (final item in collections) ...item.readings];

  setUp(() => SharedPreferences.setMockInitialValues({}));

  Future<void> pump(WidgetTester tester, Widget home) async {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 2.75;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          apiClientProvider.overrideWithValue(FakeBackend().client),
          jsonCacheProvider.overrideWithValue(MemoryCache()),
          // Aset besar dibaca di isolate, yang tidak jalan di waktu tiruan.
          dzikirCollectionsProvider.overrideWith((ref) async => collections),
        ],
        child: MaterialApp(theme: AppTheme.light, home: home),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> tapText(WidgetTester tester, String text) async {
    await tester.ensureVisible(find.text(text).first);
    await tester.pumpAndSettle();
    await tester.tap(find.text(text).first);
    await tester.pumpAndSettle();
  }

  test('semua hadis sahih riwayat Bukhari atau Muslim', () {
    for (final reading in readings) {
      final hadith = reading.hadith;
      if (hadith == null) {
        expect(reading.verses, isNotEmpty, reason: reading.title);
        expect(reading.arabic, isNull, reason: reading.title);
        expect(reading.counters, isEmpty, reason: reading.title);
        continue;
      }
      expect(['Sahih', 'Hadis sahih'], contains(hadith.grade));
      expect(
        hadith.attribution,
        matches(RegExp("Bukhari|Muslim|Muttafaq 'alaih")),
        reason: hadith.id,
      );
    }
  });

  test('lafaz dan cara membaca adalah potongan persis dari hadisnya', () {
    for (final reading in readings) {
      final hadith = reading.hadith;
      for (final piece in reading.arabic?.split('\n') ?? const <String>[]) {
        expect(hadith!.arabic, contains(piece), reason: reading.title);
      }
      for (final piece in [reading.latin, reading.practice].nonNulls) {
        expect(hadith!.translation, contains(piece), reason: reading.title);
      }
    }
  });

  testWidgets('setiap kumpulan bacaan dapat dibuka', (tester) async {
    await pump(tester, const DzikirScreen());
    expect(find.text('Doa Bepergian'), findsNothing);

    for (final item in collections) {
      await tester.drag(find.byType(ListView), const Offset(0, 1000));
      await tester.pumpAndSettle();
      await tapText(tester, item.isDoa ? 'Doa' : 'Dzikir');
      await tester.scrollUntilVisible(find.text(item.title), 100);
      await tapText(tester, item.title);
      expect(find.text(item.readings.first.title), findsOneWidget);
      expect(tester.takeException(), isNull, reason: item.title);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
    }
  });

  testWidgets('bacaan digeser ke samping, satu per halaman', (tester) async {
    await pump(tester, const DzikirScreen());
    await tapText(tester, 'Dzikir Setelah Salat');
    final titles = [
      for (final reading
          in collections.firstWhere((c) => c.id == 'setelah-salat').readings)
        reading.title,
    ];
    expect(find.text('1 dari 4'), findsOneWidget);
    expect(find.text(titles[1]), findsNothing);
    await tapText(tester, 'Istigfar 0 dari 3');

    await tester.fling(find.byType(PageView), const Offset(-300, 0), 1000);
    await tester.pumpAndSettle();
    expect(find.text(titles[1]), findsOneWidget);
    expect(find.text(titles[0]), findsNothing);
    expect(find.text('2 dari 4'), findsOneWidget);

    for (var page = 3; page <= 4; page++) {
      await tester.tap(find.byTooltip('Bacaan berikutnya'));
      await tester.pumpAndSettle();
      expect(find.text('$page dari 4'), findsOneWidget);
    }
    // Halaman terakhir tidak punya lanjutan.
    await tester.tap(find.byTooltip('Bacaan berikutnya'));
    await tester.pumpAndSettle();
    expect(find.text(titles[3]), findsOneWidget);

    // Hitungan di halaman pertama masih ada.
    for (var page = 3; page >= 1; page--) {
      await tester.tap(find.byTooltip('Bacaan sebelumnya'));
      await tester.pumpAndSettle();
    }
    expect(find.text('Istigfar 1 dari 3'), findsOneWidget);
  });

  testWidgets('setiap bacaan muat di layar kecil dengan huruf besar', (
    tester,
  ) async {
    for (final item in collections) {
      await pump(tester, ReadingScreen(item, key: ValueKey(item.id)));
      tester.view.physicalSize = const Size(640, 1136);
      tester.view.devicePixelRatio = 2;
      tester.platformDispatcher.textScaleFactorTestValue = 1.5;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await tester.pumpAndSettle();

      for (final reading in item.readings) {
        expect(find.text(reading.title), findsOneWidget);
        expect(tester.takeException(), isNull, reason: reading.title);
        if (reading == item.readings.last) break;
        await tester.tap(find.byTooltip('Bacaan berikutnya'));
        await tester.pumpAndSettle();
      }
    }
  });

  testWidgets('hitungan bacaan berhenti di jumlahnya', (tester) async {
    await pump(tester, const DzikirScreen());
    await tapText(tester, 'Dzikir Setelah Salat');

    await tapText(tester, 'Istigfar 0 dari 3');
    await tapText(tester, 'Istigfar 1 dari 3');
    await tapText(tester, 'Istigfar 2 dari 3');
    expect(find.text('Istigfar 3 kali selesai'), findsOneWidget);
    await tapText(tester, 'Istigfar 3 kali selesai');
    expect(find.text('Istigfar 3 kali selesai'), findsOneWidget);

    await tester.tap(find.byTooltip('Ulangi hitungan'));
    await tester.pumpAndSettle();
    expect(find.text('Istigfar 0 dari 3'), findsOneWidget);
  });

  testWidgets('hadis lengkap beserta sumbernya', (tester) async {
    await pump(tester, const DzikirScreen());
    await tapText(tester, 'Dzikir Pagi');
    await tapText(tester, 'HR. Bukhari');
    expect(
      find.text('Sumber: hadeethenc.com/id/browse/hadith/5503'),
      findsOneWidget,
    );
  });

  testWidgets('ayat yang belum ada di server diberi keterangan', (
    tester,
  ) async {
    await pump(tester, const DzikirScreen());
    await tapText(tester, 'Doa');
    await tapText(tester, 'Doa dari Al-Qur\'an');
    // Doa keempat adalah 3:8. Data uji hanya berisi surah 1 dan 2.
    for (var page = 1; page < 4; page++) {
      await tester.tap(find.byTooltip('Bacaan berikutnya'));
      await tester.pumpAndSettle();
    }
    expect(find.text('Al-Qur\'an 3:8'), findsOneWidget);
    expect(find.text('Ayat ini belum tersedia di server.'), findsOneWidget);
  });

  testWidgets('ayat memakai teks dan terjemahan dari data Al-Qur\'an', (
    tester,
  ) async {
    await pump(
      tester,
      const ReadingScreen(
        DzikirCollection(
          id: 'uji',
          title: 'Uji',
          subtitle: '',
          isDoa: true,
          readings: [
            DzikirReading(
              title: 'Dua surah',
              verses: [VerseRange(1, 1, 2), VerseRange(2, 1, 1)],
            ),
          ],
        ),
      ),
    );

    final verses = readFixture('chapter_verses')! as Map<String, dynamic>;
    final [first, second, ...] = [
      for (final verse in verses['1'] as List)
        QuranAyah.fromJson(verse as Map<String, dynamic>),
    ];
    expect(find.text('${first.text} ${second.text}'), findsOneWidget);
    // Terjemahan bawaan, bukan terjemahan 33 di fixture.
    expect(
      find.text('Segala puji bagi Allah, Tuhan semesta alam.'),
      findsOneWidget,
    );
    expect(find.text('Al-Qur\'an 1:1-2, 2:1'), findsOneWidget);
  });

  testWidgets('tasbih menghitung, menyimpan, dan mengulang', (tester) async {
    SharedPreferences.setMockInitialValues({'tasbih_count': 32});
    await pump(tester, const TasbihScreen());
    final circle = find.bySemanticsLabel('Hitung');

    await tester.tap(circle);
    await tester.pumpAndSettle();
    expect(find.text('1 putaran selesai · total 33'), findsOneWidget);
    await tester.tap(circle);
    await tester.pumpAndSettle();
    expect(find.text('1'), findsOneWidget);

    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getInt('tasbih_count'), 34);

    await tapText(tester, '100');
    expect(find.text('0 putaran selesai · total 0'), findsOneWidget);
    await tester.tap(circle);
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Ulangi dari nol'));
    await tester.pumpAndSettle();
    expect(prefs.getInt('tasbih_count'), 0);
  });
}
