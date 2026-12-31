import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:salima/core/network/api_client.dart';
import 'package:salima/core/storage/json_cache.dart';
import 'package:salima/core/storage/secure_store.dart';
import 'package:salima/core/theme/app_theme.dart';
import 'package:salima/features/quran/data/models/quran_ayah.dart';
import 'package:salima/features/quran/data/models/surah.dart';
import 'package:salima/features/quran/data/models/tafsir.dart';
import 'package:salima/features/quran/data/repositories/quran_repository.dart';
import 'package:salima/features/quran/presentation/providers/quran_audio_provider.dart';
import 'package:salima/features/quran/presentation/providers/quran_provider.dart';
import 'package:salima/features/quran/presentation/providers/recitation_download_provider.dart';
import 'package:salima/features/tafsir/presentation/tafsir_kitab_screen.dart';
import 'package:salima/features/tafsir/presentation/tafsir_provider.dart';
import 'package:salima/features/tafsir/presentation/tafsir_reading_screen.dart';
import 'package:salima/features/tafsir/presentation/tafsir_verse_screen.dart';
import 'package:salima/features/tafsir/presentation/widgets/tafsir_text.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support.dart';

/// Isi `fixtures/tafsirs.json` berasal dari QuranEnc dan Quran Foundation, dan
/// sudah melewati backend.
void main() {
  late FakeBackend backend;
  late FakeAudioEngine audio;

  setUpAll(() async {
    for (final (family, asset) in [
      ('UthmanicHafs', 'quran/uthmanic_hafs/Uthmanic_hafs.ttf'),
      ('Inter', 'Inter-Regular.ttf'),
      ('NotoNaskhArabic', 'NotoNaskhArabic-Regular.ttf'),
      ('PlusJakartaSans', 'PlusJakartaSans-Bold.ttf'),
      ('SalimaIcons', 'salima_icons/SalimaIcons.ttf'),
      ('SalimaIconsFill', 'salima_icons/SalimaIconsFill.ttf'),
      ('SalimaIconsMain', 'salima_icons/SalimaIconsMain.ttf'),
      ('SalimaIconsAccent', 'salima_icons/SalimaIconsAccent.ttf'),
    ]) {
      await (FontLoader(
        family,
      )..addFont(rootBundle.load('assets/fonts/$asset'))).load();
    }
  });

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    backend = FakeBackend();
    audio = FakeAudioEngine();
  });

  Surah surah(int number) => Surah.fromJson(
    ((backend.chapters! as Map)['chapters'] as List)[number - 1]
        as Map<String, dynamic>,
  );

  Future<void> pump(WidgetTester tester, Widget home) async {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 2.75;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          apiClientProvider.overrideWithValue(backend.client),
          jsonCacheProvider.overrideWithValue(MemoryCache()),
          secureStoreProvider.overrideWithValue(MemorySecureStore()),
          quranAudioEngineProvider.overrideWithValue(audio),
          recitationStoreProvider.overrideWithValue(MemoryRecitationStore()),
          ayahProvider((2, 153)).overrideWith((ref) async => _ayah153),
        ],
        child: MaterialApp(theme: AppTheme.light, home: home),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> tapText(WidgetTester tester, Finder target) async {
    await tester.ensureVisible(target);
    await tester.pumpAndSettle();
    await tester.tap(target);
    await tester.pumpAndSettle();
  }

  String lastTafsir() =>
      backend.requests.lastWhere((path) => path.startsWith('/quran/tafsirs/'));

  testWidgets('kitab dipilih lalu diingat', (tester) async {
    await pump(tester, const TafsirKitabScreen());
    expect(find.text('Al-Mukhtashar'), findsOneWidget);

    await tester.drag(find.byType(CustomScrollView), const Offset(0, -600));
    await tester.pumpAndSettle();
    expect(find.text('Tafsir Ath-Thabari').hitTestable(), findsOneWidget);
    // Bilah hijau tetap di atas, di belakang jam dan ikon status yang putih.
    expect(find.byTooltip('Sumber tafsir').hitTestable(), findsOneWidget);
    await tapText(tester, find.text('Tafsir As-Sa\'di'));
    await tapText(tester, find.text('Lanjutkan'));

    // Belum pernah membaca, jadi mulai dari Al-Fatihah.
    expect(find.text('Al-Fatihah'), findsOneWidget);
    expect(backend.requests, contains('/quran/tafsirs/as-sadi-ar/verses/1:1'));
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('tafsir_kitab'), 'as-sadi-ar');
  });

  testWidgets('ayat tampil dengan tafsir, dan pindah ayat', (tester) async {
    await pump(tester, TafsirVerseScreen(surah: surah(2), ayahNumber: 153));

    expect(find.text('Ayat 153'), findsOneWidget);
    expect(find.textContaining('Dia senantiasa membimbing'), findsOneWidget);

    await tester.tap(find.byTooltip('Ayat sebelumnya'));
    await tester.pumpAndSettle();
    expect(find.text('Ayat 152'), findsOneWidget);
    expect(lastTafsir(), '/quran/tafsirs/mukhtashar-id/verses/2:152');

    await tester.tap(find.byTooltip('Pilih ayat'));
    await tester.pumpAndSettle();
    await tapText(tester, find.text('Ganti surah'));
    await tester.enterText(find.byType(TextField), 'fatihah');
    await tester.pumpAndSettle();
    await tapText(tester, find.text('Al-Fatihah'));
    await tapText(tester, find.text('7'));

    expect(find.text('Surah ke-1 · 7 Ayat'), findsOneWidget);
    expect(lastTafsir(), '/quran/tafsirs/mukhtashar-id/verses/1:7');
    expect(find.textContaining('Kitab ini tidak memuat'), findsOneWidget);
    final next = tester.widget<IconButton>(
      find
          .ancestor(
            of: find.byTooltip('Ayat berikutnya'),
            matching: find.byType(IconButton),
          )
          .first,
    );
    expect(next.onPressed, isNull);
  });

  testWidgets('tafsir gabungan dibaca lengkap dengan rujukannya', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({'tafsir_kitab': 'ibnu-katsir-en'});
    await pump(tester, TafsirVerseScreen(surah: surah(2), ayahNumber: 153));

    expect(find.textContaining('Ayat 153–154 dibahas bersama'), findsOneWidget);
    await tapText(tester, find.text('Baca lengkap'));
    expect(find.byType(TafsirReadingScreen), findsOneWidget);

    await tester.scrollUntilVisible(
      find.text('Rujukan'),
      600,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('Sumber: Quran Foundation.'), findsOneWidget);
  });

  testWidgets('ukuran teks bacaan disimpan', (tester) async {
    await pump(tester, TafsirVerseScreen(surah: surah(2), ayahNumber: 153));
    await tapText(tester, find.text('Baca lengkap'));

    expect(
      find.textContaining('Sumber: QuranEnc.com, versi 1.0.0.'),
      findsOneWidget,
    );
    double height() => tester.getSize(find.byType(TafsirBlockView)).height;
    final before = height();

    await tester.tap(find.byTooltip('Ukuran teks'));
    await tester.pumpAndSettle();
    await tester.tapAt(
      tester.getTopRight(find.byType(Slider)) + const Offset(-28, 24),
    );
    await tester.pumpAndSettle();

    expect(height(), greaterThan(before * 1.5));
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getDouble('tafsir_text_scale'), TafsirTextScaleNotifier.max);
  });

  testWidgets('tanpa koneksi, pesannya langsung tampil', (tester) async {
    await pump(tester, TafsirVerseScreen(surah: surah(2), ayahNumber: 153));
    backend.offline = true;
    await tester.tap(find.byTooltip('Ayat sebelumnya'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(
      find.textContaining('Tidak dapat terhubung ke server'),
      findsOneWidget,
    );
    await tester.pumpAndSettle();
  });

  testWidgets('kegagalan server dapat dicoba lagi', (tester) async {
    const path = '/quran/tafsirs/mukhtashar-id/verses/2:153';
    backend.failing[path] = (
      502,
      {'success': false, 'message': 'Gagal mengambil tafsir.'},
    );
    await pump(tester, TafsirVerseScreen(surah: surah(2), ayahNumber: 153));
    expect(find.text('Gagal mengambil tafsir.'), findsOneWidget);

    backend.failing.clear();
    await tapText(tester, find.text('Coba lagi'));
    expect(find.textContaining('Dia senantiasa membimbing'), findsOneWidget);
  });

  test('tafsir yang sudah dibaca terbuka saat offline', () async {
    final repository = QuranRepository(backend.client, MemoryCache());
    final online = await repository.getTafsir('as-sadi-ar', 2, 153);
    expect(await repository.getTafsir('as-sadi-ar', 2, 1), isNull);

    backend.offline = true;
    final offline = await repository.getTafsir('as-sadi-ar', 2, 153);
    expect(offline!.blocks.single.text, online!.blocks.single.text);
  });

  test('daftar bertingkat dibaca berurutan', () {
    final blocks = TafsirBlock.listFromJson({
      'type': 'list',
      'ordered': true,
      'items': [
        {
          'text': 'Satu',
          'children': [
            {
              'type': 'list',
              'ordered': false,
              'items': [
                {'text': 'Anak', 'children': <Object>[]},
              ],
            },
          ],
        },
        {'text': 'Dua', 'children': <Object>[]},
      ],
    });

    expect(
      [for (final b in blocks) (b.marker, b.text, b.depth)],
      [('1.', 'Satu', 0), ('•', 'Anak', 1), ('2.', 'Dua', 0)],
    );
  });

  test('cuplikan dipotong di antara kata', () {
    final text = List.filled(300, 'sabar').join(' ');
    final (parts, isCut) = TafsirPreview.cut([
      TafsirBlock(TafsirBlockType.paragraph, text),
    ]);

    expect(isCut, isTrue);
    expect(parts.single.$2, endsWith(' sabar'));
    expect(text[parts.single.$2.length], ' ');
  });
}

const _ayah153 = QuranAyah(
  surahNumber: 2,
  ayahNumber: 153,
  pageNumber: 23,
  words: [
    'يَٰٓأَيُّهَا ٱلَّذِينَ ءَامَنُواْ ٱسۡتَعِينُواْ بِٱلصَّبۡرِ وَٱلصَّلَوٰةِۚ إِنَّ ٱللَّهَ مَعَ ٱلصَّٰبِرِينَ ١٥٣',
  ],
  translation:
      'Wahai orang-orang yang beriman! Mohonlah pertolongan (kepada Allah) dengan sabar dan salat. Sungguh, Allah beserta orang-orang yang sabar.',
);
