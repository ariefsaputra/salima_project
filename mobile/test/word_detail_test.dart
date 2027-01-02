import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:salima/core/network/api_client.dart';
import 'package:salima/core/network/api_exception.dart';
import 'package:salima/core/storage/json_cache.dart';
import 'package:salima/core/storage/secure_store.dart';
import 'package:salima/core/theme/app_theme.dart';
import 'package:salima/features/quran/data/repositories/quran_repository.dart';
import 'package:salima/features/quran/presentation/providers/quran_audio_provider.dart';
import 'package:salima/features/quran/presentation/providers/quran_provider.dart';
import 'package:salima/features/quran/presentation/providers/recitation_download_provider.dart';
import 'package:salima/features/quran/presentation/screens/quran_reader_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support.dart';

Map<String, dynamic> _word(
  int position,
  String text, {
  String? meaning,
  bool isHidden = false,
  List<(String, String)> segments = const [],
  (String, int)? root,
}) => {
  'position': position,
  'text': text,
  'transliteration': 'latin $position',
  'meaning': meaning,
  'is_meaning_hidden': isHidden,
  'segments': [
    for (final (text, label) in segments)
      {'text': text, 'type': 'stem', 'label': label},
  ],
  'base_form': root == null ? null : 'ٱسْم',
  'root': root == null ? null : {'letters': root.$1, 'words_count': root.$2},
};

Map<String, dynamic> _related(
  int surah,
  int ayah,
  String text,
  String? meaning, {
  int? page = 1,
}) => {
  'chapter_id': surah,
  'verse_number': ayah,
  'page_number': page,
  'text': text,
  'meaning': meaning,
  'is_meaning_hidden': meaning == null,
};

void main() {
  late FakeBackend backend;

  setUpAll(() async {
    for (final (family, asset) in [
      ('UthmanicHafs', 'quran/uthmanic_hafs/Uthmanic_hafs.ttf'),
      ('QcfPage1', 'quran/qcf_v2/p1.ttf'),
      ('NotoNaskhArabic', 'NotoNaskhArabic-Regular.ttf'),
      ('Inter', 'Inter-Regular.ttf'),
      ('PlusJakartaSans', 'PlusJakartaSans-Bold.ttf'),
    ]) {
      await (FontLoader(
        family,
      )..addFont(rootBundle.load('assets/fonts/$asset'))).load();
    }
  });

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    backend = FakeBackend();
    backend.verseWords['1:1'] = [
      _word(
        1,
        'بِسۡمِ',
        meaning: 'dengan nama',
        segments: [
          ('بِ', 'Kata depan (huruf jar)'),
          ('سْمِ', 'Kata benda (isim)'),
        ],
        root: ('س م و', 381),
      ),
      _word(2, 'ٱللَّهِ', isHidden: true, segments: [('ٱللَّهِ', 'Nama')]),
    ];
  });

  /// Mengetuk kata ke-[position] di 1:1. Halaman 1 memakai font QCF, jadi teks
  /// yang tampil adalah kode glyph.
  Future<void> tapWord(WidgetTester tester, int position) async {
    final verse = (backend.pages['1'] as List).first as Map;
    final word = (verse['words'] as List)[position - 1] as Map;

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
          theme: AppTheme.light,
          home: const QuranReaderScreen(initialPage: 1),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text(word['code_v2'] as String));
    await tester.pumpAndSettle();
  }

  testWidgets('kata yang diketuk menampilkan arti, susunan, dan akarnya', (
    tester,
  ) async {
    await tapWord(tester, 1);

    expect(find.text('dengan nama'), findsOneWidget);
    expect(find.text('Kata depan (huruf jar)'), findsOneWidget);
    expect(find.text('Kata benda (isim)'), findsOneWidget);
    expect(find.text('ٱسْم'), findsOneWidget);
    expect(find.text('س م و'), findsOneWidget);
    expect(find.text('Akar (381 kata seakar)'), findsOneWidget);
    expect(find.textContaining('corpus.quran.com'), findsOneWidget);
    expect(find.text('Putar dari ayat ini'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('arti yang disembunyikan diberi keterangan', (tester) async {
    await tapWord(tester, 2);

    expect(find.textContaining('Arti per kata tidak ditampilkan'), findsOne);
    expect(find.text('Asal kata'), findsNothing);
  });

  testWidgets('kegagalan data kata tidak menghalangi pilihan ayat', (
    tester,
  ) async {
    backend.failing['/quran/verses/1:1/words'] = (502, {'success': false});
    await tapWord(tester, 1);

    expect(find.text('Susunan kata belum dapat dimuat.'), findsOneWidget);
    expect(find.text('Simpan bookmark'), findsOneWidget);
  });

  /// 1:1 kata pertama: 60 kata seakar, supaya daftarnya lebih dari satu bagian.
  void sendRelated() {
    final same = _related(1, 1, 'بِسۡمِ', 'dengan nama');
    backend.relatedWords['1:1:1'] = {
      'root': [
        same,
        _related(2, 19, 'ٱلسَّمَآءِ', null, page: null),
        for (var ayah = 1; ayah <= 58; ayah++)
          _related(3, ayah, 'ٱسۡمُ', 'nama ke-$ayah'),
      ],
      'form': [same],
    };
  }

  testWidgets('kata yang diketuk membuka daftar kata seakar', (tester) async {
    sendRelated();
    await tapWord(tester, 1);
    await tester.tap(find.text('Lihat surah dan ayat kata seakar'));
    await tester.pumpAndSettle();

    expect(find.text('Kata yang seakar (60)'), findsOneWidget);
    expect(find.text('Kata yang sama (1)'), findsOneWidget);
    expect(find.text('1. Al-Fatihah ayat 1'), findsOneWidget);
    expect(find.text('2. Al-Baqarah ayat 19'), findsOneWidget);
    expect(find.text('Arti tidak ditampilkan'), findsOneWidget);
    expect(find.text('Lihat surah dan ayat kata seakar'), findsNothing);

    await tester.tap(find.text('2. Al-Baqarah ayat 19'));
    await tester.pumpAndSettle();
    expect(find.text('Halaman ayat ini belum diketahui.'), findsOneWidget);

    // Kata terakhir ada di bagian kedua.
    await tester.scrollUntilVisible(
      find.text('nama ke-58'),
      600,
      scrollable: find.byType(Scrollable).last,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('daftar kata yang sama, dan ayatnya dibuka di mushaf', (
    tester,
  ) async {
    sendRelated();
    await tapWord(tester, 1);
    await tester.tap(find.text('Lihat surah dan ayat kata seakar'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Kata yang sama (1)'));
    await tester.pumpAndSettle();

    expect(find.text('2. Al-Baqarah ayat 19'), findsNothing);
    await tester.tap(find.text('1. Al-Fatihah ayat 1'));
    await tester.pumpAndSettle();
    final reader = tester.widget<QuranReaderScreen>(
      find.byType(QuranReaderScreen),
    );
    expect(reader.isLookup, isTrue);
    expect(reader.start, (1, 1));
  });

  testWidgets('server lama tanpa daftar kata seakar', (tester) async {
    backend.failing['/quran/verses/1:1/words/1/related'] = (
      404,
      {'success': false},
    );
    await tapWord(tester, 1);
    await tester.tap(find.text('Lihat surah dan ayat kata seakar'));
    await tester.pumpAndSettle();

    expect(find.textContaining('belum tersedia di server'), findsOneWidget);
    expect(find.text('dengan nama'), findsOneWidget);
  });

  test('server lama tanpa data kata, dan cache untuk offline', () async {
    final repository = QuranRepository(backend.client, MemoryCache());
    expect(await repository.getVerseWords(1, 1), hasLength(2));

    backend.offline = true;
    expect(await repository.getVerseWords(1, 1), hasLength(2));
    await expectLater(
      repository.getVerseWords(1, 2),
      throwsA(isA<ApiException>()),
    );

    backend.offline = false;
    backend.failing['/quran/verses/1:2/words'] = (404, {'success': false});
    expect(await repository.getVerseWords(1, 2), isEmpty);
  });
}
