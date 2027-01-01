import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:salima/features/quran/data/models/quran_page.dart';
import 'package:salima/features/quran/data/models/surah.dart';
import 'package:salima/features/quran/data/repositories/quran_repository.dart';
import 'package:salima/features/quran/presentation/widgets/mushaf_ornaments.dart';
import 'package:salima/features/quran/presentation/widgets/mushaf_page_view.dart';

import 'support.dart';

void main() {
  late List<Surah> surahs;
  late QuranRepository repository;

  setUp(() async {
    repository = QuranRepository(FakeBackend().client, MemoryCache());
    surahs = await repository.getSurahs();
  });

  test('hanya kata terakhir tiap ayat yang dikenali sebagai nomor', () async {
    for (final number in [1, 2, 3, 604]) {
      final page = await repository.getPage(number, surahs);
      final numbers = page.words.where((word) => word.isAyahNumber);

      expect(numbers, isNotEmpty);
      for (final MushafWord(:verseKey, :position) in numbers) {
        final last = page.words.lastWhere((word) => word.verseKey == verseKey);
        expect(position, last.position);
      }
    }
  });

  testWidgets('bingkai tidak mengubah kata, urutan, dan jumlah baris', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 2.75;
    addTearDown(tester.view.reset);

    for (final number in [1, 2, 3, 604]) {
      final page = (await tester.runAsync(
        () => repository.getPage(number, surahs),
      ))!;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: MushafSheet(
              number: number,
              child: MushafPageView(
                page: page,
                font: const MushafFont.fallback(),
                selectedVerse: page.words.first.verseKey,
                bookmarkedVerses: {page.words.last.verseKey},
                onVerseTap: (_) {},
              ),
            ),
          ),
        ),
      );

      final drawn = tester
          .widgetList<Text>(
            find.descendant(
              of: find.byType(GestureDetector),
              matching: find.byType(Text),
            ),
          )
          .map((text) => text.data)
          .toList();
      expect(drawn, [for (final word in page.words) word.text]);
      expect(
        find.byType(SurahBanner),
        findsNWidgets(page.lines.whereType<SurahHeaderLine>().length),
      );
      expect(tester.takeException(), isNull);
    }
  });
}
