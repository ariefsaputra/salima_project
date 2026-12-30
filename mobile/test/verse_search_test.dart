import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:salima/core/network/api_client.dart';
import 'package:salima/core/storage/json_cache.dart';
import 'package:salima/core/storage/secure_store.dart';
import 'package:salima/core/theme/app_theme.dart';
import 'package:salima/features/quran/data/models/last_read.dart';
import 'package:salima/features/quran/data/models/surah.dart';
import 'package:salima/features/quran/data/repositories/last_read_repository.dart';
import 'package:salima/features/quran/data/search_matcher.dart';
import 'package:salima/features/quran/presentation/providers/quran_audio_provider.dart';
import 'package:salima/features/quran/presentation/providers/quran_provider.dart';
import 'package:salima/features/quran/presentation/providers/recitation_download_provider.dart';
import 'package:salima/features/quran/presentation/screens/quran_reader_screen.dart';
import 'package:salima/features/quran/presentation/screens/surah_detail_screen.dart';
import 'package:salima/features/quran/presentation/screens/verse_search_screen.dart';
import 'package:salima/features/quran/presentation/widgets/found_verse_card.dart';
import 'package:salima/features/quran/presentation/widgets/highlighted_text.dart';
import 'package:salima/features/quran/presentation/widgets/mushaf_page_view.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support.dart';

List<String> _found(String query, String text) => [
  for (final (start, end) in SearchMatcher(query).matches(text))
    text.substring(start, end),
];

void main() {
  group('kata yang disorot', () {
    test('kata utuh yang memuat kata kunci', () {
      expect(_found('SABAR', 'Bersabarlah, dan "kesabaranmu" itu sabar.'), [
        'Bersabarlah',
        'kesabaranmu',
        'sabar',
      ]);
      expect(_found('quran', "Kitab (Al-Qur'an) ini"), ["Qur'an"]);
      expect(_found('sabar', 'Tidak ada.'), isEmpty);
    });

    test('panjang kata kunci menghitung kata yang berulang', () {
      expect(SearchMatcher('1:1').length, 2);
      expect(SearchMatcher('1').length, 1);
    });

    test('teks Arab tanpa harakat', () {
      const verse =
          'يَٰٓأَيُّهَا ٱلَّذِينَ ءَامَنُواْ ٱسۡتَعِينُواْ بِٱلصَّبۡرِ '
          'وَٱلصَّلَوٰةِۚ إِنَّ ٱللَّهَ مَعَ ٱلصَّٰبِرِينَ ١٥٣';

      expect(_found('بالصبر', verse), ['بِٱلصَّبۡرِ']);
      // Alif yang di mushaf ditulis sebagai harakat.
      expect(_found('الصابرين', verse), ['ٱلصَّٰبِرِينَ']);
      expect(_found('الله', verse), ['ٱللَّهَ']);
    });

    test('potongan teks panjang tetap memuat kata pertama yang cocok', () {
      final text = '${'kata lain ' * 20}sabar dan salat';
      final excerpt = SearchMatcher('sabar').excerpt(text, lead: 40);

      expect(excerpt, startsWith('… '));
      expect(excerpt.indexOf('sabar'), lessThan(45));
      expect(text, endsWith(excerpt.substring(2)));
      expect(
        SearchMatcher('sabar').excerpt('dengan sabar', lead: 40),
        'dengan sabar',
      );
    });
  });

  test('surah dicari dari nama, arti, dan nomor', () {
    const surah = Surah(
      number: 2,
      nameArabic: 'البقرة',
      nameLatin: 'Al-Baqarah',
      numberOfAyahs: 286,
      revelation: 'Madaniyah',
      startPage: 2,
      translation: 'Sapi',
    );

    for (final query in ['al baqarah', 'surat al-baqarah', 'sapi', '2']) {
      expect(surah.matches(query), isTrue, reason: query);
    }
    for (final query in ['pi', '22', 'an nas']) {
      expect(surah.matches(query), isFalse, reason: query);
    }
  });

  testWidgets('teks panjang dipotong di antara kata', (tester) async {
    const text =
        'وَلَنَبۡلُوَنَّكُم بِشَيۡءٖ مِّنَ ٱلۡخَوۡفِ وَٱلۡجُوعِ وَنَقۡصٖ';

    for (final width in [120.0, 170.0, 230.0]) {
      await tester.pumpWidget(
        MaterialApp(
          home: Center(
            child: SizedBox(
              width: width,
              child: const HighlightedText(
                text,
                ranges: [(0, 5)],
                style: TextStyle(fontSize: 14),
                textDirection: TextDirection.rtl,
                maxLines: 2,
              ),
            ),
          ),
        ),
      );
      final shown = tester
          .widget<RichText>(find.byType(RichText))
          .text
          .toPlainText();
      expect(shown, endsWith(' …'));
      expect('$text ', startsWith(shown.replaceFirst('…', '')));
    }
  });

  group('layar', () {
    late FakeBackend backend;

    setUpAll(() async {
      for (final (family, asset) in [
        ('UthmanicHafs', 'quran/uthmanic_hafs/Uthmanic_hafs.ttf'),
        ('Inter', 'Inter-Regular.ttf'),
        ('PlusJakartaSans', 'PlusJakartaSans-Bold.ttf'),
      ]) {
        final loader = FontLoader(family)
          ..addFont(rootBundle.load('assets/fonts/$asset'));
        await loader.load();
      }
    });

    setUp(() {
      SharedPreferences.setMockInitialValues({});
      backend = FakeBackend();
    });

    Future<void> pump(WidgetTester tester, {ThemeData? theme}) async {
      tester.view.physicalSize = const Size(1080, 2340);
      tester.view.devicePixelRatio = 2.75;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            apiClientProvider.overrideWithValue(backend.client),
            jsonCacheProvider.overrideWithValue(MemoryCache()),
            secureStoreProvider.overrideWithValue(MemorySecureStore()),
            mushafFontLoaderProvider.overrideWithValue(BundledFontsOnly()),
            quranAudioEngineProvider.overrideWithValue(FakeAudioEngine()),
            recitationStoreProvider.overrideWithValue(MemoryRecitationStore()),
          ],
          child: MaterialApp(
            theme: theme ?? AppTheme.light,
            home: const VerseSearchScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    Future<void> type(WidgetTester tester, String query) async {
      await tester.enterText(find.byType(TextField), query);
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpAndSettle();
    }

    Finder summary(int count) =>
        find.textContaining('Ditemukan $count ayat', findRichText: true);

    testWidgets('kata dicari sekali setelah selesai mengetik', (tester) async {
      await pump(tester);
      expect(find.text('Cari di Al-Qur\'an'), findsOneWidget);

      for (final part in ['pe', 'petun', 'petunjuk']) {
        await tester.enterText(find.byType(TextField), part);
        await tester.pump(const Duration(milliseconds: 100));
      }
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpAndSettle();

      expect(backend.searches.map((search) => search['q']), ['petunjuk']);
      expect(summary(2), findsOneWidget);
      expect(find.text('Ayat (2)'), findsOneWidget);
      expect(find.text('Al-Baqarah · Ayat 2'), findsOneWidget);

      final highlights = tester
          .widgetList<HighlightedText>(find.byType(HighlightedText))
          .where((text) => text.ranges.isNotEmpty);
      expect(highlights, hasLength(2));

      await tester.tap(find.byTooltip('Simpan bookmark ayat 2'));
      await tester.pumpAndSettle();
      expect(find.byTooltip('Hapus bookmark ayat 2'), findsOneWidget);

      await tester.tap(find.text('Al-Baqarah · Ayat 2'));
      await tester.pumpAndSettle();
      expect(find.byType(QuranReaderScreen), findsOneWidget);
      expect(find.text('Juz 1 · Halaman 2'), findsOneWidget);
    });

    testWidgets('ayat dari pencarian ditandai tanpa mengubah terakhir dibaca', (
      tester,
    ) async {
      final repository = LastReadRepository(backend.client);
      Future<(int, int)> lastRead() async {
        final saved = (await repository.getLastRead())!;
        return (saved.surahNumber, saved.ayahNumber);
      }

      String? marked() => tester
          .widgetList<MushafPageView>(find.byType(MushafPageView))
          .firstWhere((view) => view.page.number == 2)
          .selectedVerse;

      await repository.saveLastRead(
        LastRead(
          surahNumber: 1,
          ayahNumber: 5,
          surahName: 'Al-Fatihah',
          pageNumber: 1,
          updatedAt: DateTime.utc(2026),
        ),
      );
      await pump(tester);
      await type(tester, '2:2');
      await tester.tap(find.text('Al-Baqarah · Ayat 2'));
      await tester.pumpAndSettle();
      expect(marked(), '2:2');
      expect(await lastRead(), (1, 5));

      // Melihat halaman sebelah untuk konteks juga tidak dicatat.
      await tester.tap(find.byTooltip('Halaman berikutnya'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Halaman sebelumnya'));
      await tester.pumpAndSettle();
      expect(marked(), '2:2');
      expect(await lastRead(), (1, 5));

      await tester.tap(find.text('هُدٗى').first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Tandai terakhir dibaca'));
      await tester.pumpAndSettle();
      expect(await lastRead(), (2, 2));

      // Setelah ditandai, halaman berikutnya dicatat seperti biasa.
      await tester.tap(find.byTooltip('Halaman sebelumnya'));
      await tester.pumpAndSettle();
      expect((await lastRead()).$1, 1);
    });

    testWidgets('halaman hasil, saringan surah, dan bahasa terjemahan', (
      tester,
    ) async {
      await pump(tester);
      await type(tester, 'an');
      final total = int.parse(
        RegExp(r'\d+').firstMatch(
          tester.widget<Text>(find.textContaining('Ayat (')).data!,
        )![0]!,
      );
      expect(total, greaterThan(10));

      await tester.scrollUntilVisible(
        find.byTooltip('Hasil berikutnya'),
        300,
        scrollable: find.byType(Scrollable).last,
      );
      expect(find.text('1 – 10 dari $total ayat'), findsOneWidget);
      await tester.tap(find.byTooltip('Hasil berikutnya'));
      await tester.pumpAndSettle();
      expect(backend.searches.last['page'], 2);
      expect(find.byType(FoundVerseCard), findsWidgets);

      await tester.tap(find.byTooltip('Saring menurut surah'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('1. Al-Fatihah'));
      await tester.pumpAndSettle();
      expect(backend.searches.last['chapter'], 1);
      expect(backend.searches.last['page'], 1);
      expect(find.textContaining('Al-Baqarah ·'), findsNothing);

      await tester.tap(find.byTooltip('Cari di semua surah'));
      await tester.pumpAndSettle();
      await tester.tap(find.textContaining('Terjemah ('));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Inggris'));
      await tester.pumpAndSettle();
      expect(backend.searches.last['translation'], 85);
      expect(backend.searches.last.containsKey('chapter'), isFalse);
    });

    testWidgets('nama surah dan nomor ayat', (tester) async {
      await pump(tester);
      await type(tester, 'ikhlas');
      await tester.tap(find.text('Al-Ikhlas'));
      await tester.pumpAndSettle();
      expect(find.byType(SurahDetailScreen), findsOneWidget);
      Navigator.of(tester.element(find.byType(SurahDetailScreen))).pop();
      await tester.pumpAndSettle();

      await type(tester, '2:5');
      expect(find.text('Al-Baqarah · Ayat 5'), findsOneWidget);

      // Satu huruf ditolak server, jadi tidak dikirim.
      final sent = backend.searches.length;
      await type(tester, '1');
      expect(find.text('Al-Fatihah'), findsOneWidget);
      expect(backend.searches, hasLength(sent));
    });

    testWidgets('indeks belum lengkap, offline, lalu dicoba lagi', (
      tester,
    ) async {
      await pump(tester);
      await type(tester, 'zakariya');
      expect(find.text('Ayat tidak ditemukan'), findsOneWidget);
      expect(find.textContaining('baru memuat 2 dari 114'), findsOneWidget);

      backend.offline = true;
      await type(tester, 'petunjuk');
      expect(find.text('Pencarian belum berhasil'), findsOneWidget);

      backend.offline = false;
      await tester.tap(find.text('Coba lagi'));
      await tester.pumpAndSettle();
      expect(summary(2), findsOneWidget);
      expect(find.text('Ayat (2)'), findsOneWidget);
    });

    testWidgets('tema gelap dan huruf besar tidak merusak susunan', (
      tester,
    ) async {
      tester.platformDispatcher.textScaleFactorTestValue = 1.8;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await pump(tester, theme: AppTheme.dark);
      await type(tester, 'yang');
      await tester.drag(find.byType(ListView).last, const Offset(0, -4000));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  });
}
