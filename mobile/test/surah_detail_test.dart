import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:salima/features/quran/data/models/indonesian_translation.dart';
import 'package:salima/features/quran/data/repositories/quran_repository.dart';
import 'package:salima/features/quran/presentation/widgets/ayah_with_translation.dart';
import 'package:salima/features/quran/presentation/widgets/mushaf_page_view.dart';
import 'package:salima/features/quran/presentation/widgets/surah_heading.dart';

import 'support.dart';

void main() {
  late QuranRepository repository;

  setUp(
    () => repository = QuranRepository(FakeBackend().client, MemoryCache()),
  );

  Future<void> pump(WidgetTester tester, Widget child) => tester.pumpWidget(
    MaterialApp(
      home: Scaffold(body: SingleChildScrollView(child: child)),
    ),
  );

  testWidgets('pewarnaan nomor ayat tidak mengubah teks ayat', (tester) async {
    for (final surah in [1, 2]) {
      final ayahs = (await tester.runAsync(
        () => repository.getAyahs(surah, 1, IndonesianTranslation.standard),
      ))!;
      expect(ayahs, isNotEmpty);
      for (final ayah in ayahs) {
        await pump(tester, AyahWithTranslation(ayah: ayah));
        expect(find.text(ayah.text), findsOneWidget);
      }
    }
  });

  testWidgets('basmalah di kepala surah, kecuali Al-Fatihah dan At-Taubah', (
    tester,
  ) async {
    final surahs = (await tester.runAsync(repository.getSurahs))!;
    for (final surah in surahs) {
      await pump(tester, SurahHeading(surah: surah));
      expect(
        find.byType(Basmalah),
        surah.number == 1 || surah.number == 9 ? findsNothing : findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    }
  });
}
