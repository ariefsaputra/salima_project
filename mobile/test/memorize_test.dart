import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:salima/core/network/api_client.dart';
import 'package:salima/core/storage/json_cache.dart';
import 'package:salima/core/storage/secure_store.dart';
import 'package:salima/core/theme/app_icons.dart';
import 'package:salima/core/theme/app_theme.dart';
import 'package:salima/features/memorize/data/memorize_scope.dart';
import 'package:salima/features/memorize/data/memorize_settings.dart';
import 'package:salima/features/memorize/presentation/memorize_audio_provider.dart';
import 'package:salima/features/memorize/presentation/memorize_screen.dart';
import 'package:salima/features/memorize/presentation/memorize_settings_provider.dart';
import 'package:salima/features/progress/data/progress_targets.dart';
import 'package:salima/features/progress/data/quran_progress.dart';
import 'package:salima/features/progress/data/tahfidz_progress.dart';
import 'package:salima/features/progress/presentation/progress_screen.dart';
import 'package:salima/features/progress/presentation/quran_progress_provider.dart';
import 'package:salima/features/quran/data/models/quran_page.dart';
import 'package:salima/features/quran/data/models/surah.dart';
import 'package:salima/features/quran/data/repositories/quran_repository.dart';
import 'package:salima/features/quran/presentation/providers/quran_audio_provider.dart';
import 'package:salima/features/quran/presentation/providers/quran_provider.dart';
import 'package:salima/features/quran/presentation/providers/recitation_download_provider.dart';
import 'package:salima/features/quran/presentation/screens/quran_reader_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support.dart';

final _surahs = [
  for (final json in (readFixture('chapters')! as Map)['chapters'] as List)
    Surah.fromJson(json as Map<String, dynamic>),
];

Surah _surah(int number) => _surahs[number - 1];

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late FakeBackend backend;
  late FakeAudioEngine engine;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    backend = FakeBackend();
    engine = FakeAudioEngine()..duration = const Duration(seconds: 4);
  });

  ProviderContainer container() => ProviderContainer(
    overrides: [
      apiClientProvider.overrideWithValue(backend.client),
      jsonCacheProvider.overrideWithValue(MemoryCache()),
      secureStoreProvider.overrideWithValue(MemorySecureStore()),
      mushafFontLoaderProvider.overrideWithValue(BundledFontsOnly()),
      quranAudioEngineProvider.overrideWithValue(engine),
      recitationStoreProvider.overrideWithValue(MemoryRecitationStore()),
      clockProvider.overrideWithValue(() => DateTime(2027, 1, 1, 21)),
    ],
  );

  group('kata yang ditutup', () {
    late MushafPage page;

    setUp(() async {
      page = await QuranRepository(
        backend.client,
        MemoryCache(),
      ).getPage(604, _surahs);
    });

    List<(Verse, int)> visible(
      MemorizeScope scope,
      MemorizeLevel level, {
      int hintWords = 1,
      Set<Verse> opened = const {},
    }) => [
      for (final word in page.words)
        if (!word.isAyahNumber &&
            scope.contains(word.verse) &&
            !isWordHidden(
              word,
              level: level,
              scope: scope,
              hintWords: hintWords,
              firstVerse: scope.firstOn(page),
              opened: opened,
            ))
          (word.verse, word.position),
    ];
    final ikhlas = MemorizeScope.surah(_surah(112));

    test('setiap tingkat', () {
      expect(visible(ikhlas, MemorizeLevel.full), hasLength(15));
      expect(visible(ikhlas, MemorizeLevel.firstWords), [
        for (var ayah = 1; ayah <= 4; ayah++) ((112, ayah), 1),
      ]);
      expect(
        visible(ikhlas, MemorizeLevel.firstWords, hintWords: 2),
        hasLength(8),
      );
      expect(
        visible(ikhlas, MemorizeLevel.firstAyah).map((word) => word.$1).toSet(),
        {(112, 1)},
      );
      expect(visible(ikhlas, MemorizeLevel.hidden), isEmpty);
      expect(visible(ikhlas, MemorizeLevel.hidden, opened: {(112, 2)}), [
        ((112, 2), 1),
        ((112, 2), 2),
      ]);
    });

    test('nomor ayat dan ayat di luar bagian tidak pernah ditutup', () {
      final scope = MemorizeScope.verses(_surah(113), 2, 3);
      final hidden = page.words.where(
        (word) => isWordHidden(
          word,
          level: MemorizeLevel.hidden,
          scope: scope,
          hintWords: 1,
          firstVerse: scope.firstOn(page),
          opened: const {},
        ),
      );
      expect(hidden.map((word) => word.verse).toSet(), {(113, 2), (113, 3)});
      expect(hidden.any((word) => word.isAyahNumber), isFalse);
      expect(scope.versesOn(page), [(113, 2), (113, 3)]);
      expect(const MemorizeScope.page().versesOn(page), hasLength(15));
    });
  });

  test('jatah hafalan mengikuti sisa target dan berhenti di yang hafal', () {
    var progress = QuranProgress().withMarks(
      MarkKind.tahfidz,
      114,
      [1, 5],
      isMarked: true,
      date: '2026-12-01',
      now: DateTime(2026, 12),
    );
    TahfidzProgress of(int daily) => TahfidzProgress(
      progress,
      target: TahfidzTarget(
        scope: TahfidzScope.juz,
        number: 30,
        fromLast: true,
        dailyVerses: daily,
        updatedAt: DateTime(2026),
      ),
      surahs: _surahs,
      today: DateTime(2027),
    );
    (int, int) range(int daily) =>
        (of(daily).portion!.first, of(daily).portion!.last);

    expect(range(2), (2, 3));
    expect(range(10), (2, 4));

    progress = progress.withMarks(
      MarkKind.tahfidz,
      114,
      [2],
      isMarked: true,
      date: '2027-01-01',
      now: DateTime(2027),
    );
    expect(range(2), (3, 3));
    expect(range(1), (3, 3));
  });

  test('pengaturan diingat, dan isi yang rusak diabaikan', () async {
    final app = container();
    addTearDown(app.dispose);
    await app
        .read(memorizeSettingsProvider.notifier)
        .change((it) => it.copyWith(hintWords: 2, pausesToEcho: false));

    final next = container();
    addTearDown(next.dispose);
    final saved = await next.read(memorizeSettingsProvider.future);
    expect((saved.hintWords, saved.repeats, saved.pausesToEcho), (2, 3, false));

    final broken = MemorizeSettings.fromJson({
      'repeats': -4,
      'hint_words': 'x',
    });
    expect((broken.hintWords, broken.repeats), (1, 3));
  });

  group('audio', () {
    late ProviderContainer app;

    setUp(() async {
      app = container();
      addTearDown(app.dispose);
      app.listen(memorizeAudioProvider, (_, _) {});
      app.listen(quranAudioProvider, (_, _) {});
      await app.read(surahListProvider.future);
      await app.read(memorizeSettingsProvider.future);
    });

    MemorizeAudioNotifier player() => app.read(memorizeAudioProvider.notifier);
    MemorizeAudio? audio() => app.read(memorizeAudioProvider);
    Future<void> settings(MemorizeSettings Function(MemorizeSettings) change) =>
        app.read(memorizeSettingsProvider.notifier).change(change);
    const verses = [(112, 1), (112, 2)];

    test('tiap ayat diulang sesuai pilihan, lalu selesai', () async {
      await settings((it) => it.copyWith(pausesToEcho: false));
      await player().play(verses, verses.first);

      final heard = <(String, int)>[];
      while (audio() != null && heard.length < 10) {
        expect(audio()!.phase, MemorizeAudioPhase.playing);
        heard.add((engine.current, audio()!.round));
        engine.finishAyah();
        await pumpEventQueue();
      }
      expect(heard, [
        for (final ayah in ['112001', '112002'])
          for (var round = 1; round <= 3; round++) (ayah, round),
      ]);
      expect(engine.playing, isFalse);
    });

    test('murottal biasa ditutup lebih dulu', () async {
      await app.read(quranAudioProvider.notifier).playFrom(_surah(1), 1);
      await player().play(verses, verses.last);
      expect(app.read(quranAudioProvider), isNull);
      expect(engine.current, '112002');
    });

    test('terus mengulang sampai pilihannya diubah', () async {
      await settings((it) => it.copyWith(pausesToEcho: false, repeats: 0));
      await player().play(verses, verses.first);
      for (var i = 0; i < 12; i++) {
        engine.finishAyah();
        await pumpEventQueue();
      }
      expect((engine.current, audio()!.round), ('112001', 13));

      await settings((it) => it.copyWith(repeats: 1));
      engine.finishAyah();
      await pumpEventQueue();
      expect((engine.current, audio()!.round), ('112002', 1));
    });

    test('koneksi terputus dapat dicoba lagi', () async {
      await player().play(verses, verses.last);
      engine.breakConnection();
      expect(audio()!.phase, MemorizeAudioPhase.failed);
      await player().toggle();
      expect(audio()!.phase, MemorizeAudioPhase.playing);
      expect(engine.current, '112002');
    });

    test('audio yang belum ada menampilkan pesan server', () async {
      backend.failing['/quran/recitations/7/chapters/114/verses'] = (
        404,
        {'success': false, 'message': 'Audio belum tersedia.'},
      );
      await player().play([(114, 1)], (114, 1));
      expect(audio()!.error, 'Audio belum tersedia.');
    });
  });

  group('layar', () {
    Future<ProviderContainer> pump(WidgetTester tester, Widget screen) async {
      tester.view.physicalSize = const Size(1080, 2340);
      tester.view.devicePixelRatio = 2.75;
      addTearDown(tester.view.reset);
      final app = container();
      addTearDown(app.dispose);
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: app,
          child: MaterialApp(
            theme: AppTheme.light,
            home: Builder(
              builder: (context) => Scaffold(
                body: TextButton(
                  onPressed: () => Navigator.push(
                    context,
                    MaterialPageRoute<void>(builder: (_) => screen),
                  ),
                  child: const Text('Buka'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Buka'));
      await tester.pumpAndSettle();
      return app;
    }

    Set<int> memorized(ProviderContainer app, int surah) => app
        .read(quranProgressProvider)
        .requireValue
        .marksOf(MarkKind.tahfidz, surah)
        .keys
        .toSet();
    Finder word(int surah, int ayah, int position) {
      final words = (backend.pages['604'] as List)
          .cast<Map<String, dynamic>>()
          .firstWhere((verse) => verse['verse_key'] == '$surah:$ayah')['words'];
      return find.text(
        ((words as List)[position - 1] as Map)['text_qpc_hafs'] as String,
      );
    }

    testWidgets('giliran menirukan sepanjang ayat, bisa dijeda', (
      tester,
    ) async {
      final app = await pump(
        tester,
        MemorizeVersesScreen(scope: MemorizeScope.surah(_surah(112))),
      );
      await tester.tap(find.byTooltip('Perdengarkan ayat'));
      for (var i = 0; i < 10; i++) {
        await tester.pump(const Duration(milliseconds: 10));
      }
      expect(find.text('Ayat 1, ke-1 dari 3'), findsOneWidget);

      engine.finishAyah();
      await tester.pump();
      expect(find.text('Giliran Anda menirukan ayat 1'), findsOneWidget);
      await tester.pump(const Duration(seconds: 3));
      expect(app.read(memorizeAudioProvider)!.round, 1);
      await tester.pump(const Duration(seconds: 1));
      await tester.pump();
      expect(find.text('Ayat 1, ke-2 dari 3'), findsOneWidget);

      engine.finishAyah();
      await tester.pump();
      await tester.tap(find.byTooltip('Jeda'));
      await tester.pump(const Duration(seconds: 30));
      expect(app.read(memorizeAudioProvider)!.round, 2);
      await tester.tap(find.byTooltip('Lanjutkan'));
      await tester.pump();
      expect(find.text('Ayat 1, ke-3 dari 3'), findsOneWidget);

      await tester.tap(find.text('Tertutup'));
      await tester.pumpAndSettle();
      expect(app.read(memorizeAudioProvider), isNull);
      expect(engine.playing, isFalse);

      await tester.tap(find.byTooltip('Perdengarkan ayat'));
      await tester.pumpAndSettle();
      expect(engine.playing, isTrue);
      await tester.tap(find.byTooltip('Tutup mode hafalan'));
      await tester.pumpAndSettle();
      expect(engine.playing, isFalse);
    });

    testWidgets('ayat tertutup dibuka, lalu yang lancar ditandai hafal', (
      tester,
    ) async {
      final app = await pump(
        tester,
        MemorizeVersesScreen(scope: MemorizeScope.verses(_surah(112), 1, 2)),
      );
      expect(word(112, 2, 2), findsOneWidget);

      await tester.tap(find.text('Kata awal'));
      await tester.pumpAndSettle();
      expect(word(112, 1, 2), findsNothing);
      expect(word(112, 2, 2), findsNothing);
      // Ayat di luar bagian ini tetap terlihat, hanya samar.
      expect(word(112, 3, 2), findsOneWidget);

      // Kata pertama Al-Ikhlas adalah yang pertama di halaman.
      await tester.tap(word(112, 1, 1).first);
      await tester.pumpAndSettle();
      expect(word(112, 1, 2), findsOneWidget);
      expect(word(112, 2, 2), findsNothing);
      expect(find.text('1 ayat dibuka'), findsOneWidget);
      await tester.tap(word(112, 1, 1).first);
      await tester.pumpAndSettle();
      expect(word(112, 1, 2), findsNothing);

      await tester.tap(find.text('Selesai'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Ayat 1 tadi sempat dibuka'), findsOneWidget);
      await tester.tap(find.text('Tandai ayat 2 hafal'));
      await tester.pumpAndSettle();
      expect(memorized(app, 112), {2});
      expect(find.text('Buka'), findsOneWidget);
      expect(find.text('1 ayat ditandai hafal.'), findsOneWidget);
    });

    testWidgets('tidak ada yang terpilih sendiri untuk satu halaman', (
      tester,
    ) async {
      final app = await pump(
        tester,
        const MemorizeScreen(initialPage: 604, scope: MemorizeScope.page()),
      );
      await tester.tap(find.text('Tertutup'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Selesai'));
      await tester.pumpAndSettle();
      expect(find.text('Pilih ayat yang sudah hafal'), findsOneWidget);
      expect(find.text('Al-Falaq'), findsOneWidget);

      await tester.tap(find.text('Pilih semua'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Tandai 15 ayat hafal'));
      await tester.pumpAndSettle();
      expect(memorized(app, 112), {1, 2, 3, 4});
      expect(memorized(app, 113), hasLength(5));
      expect(memorized(app, 114), hasLength(6));
    });

    testWidgets('murajaah dicatat dari surah yang sudah hafal', (tester) async {
      final app = await pump(
        tester,
        MemorizeVersesScreen(
          scope: MemorizeScope.surah(_surah(112)),
          level: MemorizeLevel.firstAyah,
        ),
      );
      await app.read(quranProgressProvider.notifier).mark(
        MarkKind.tahfidz,
        112,
        [1, 2, 3, 4],
        date: '2026-12-20',
      );
      // Ayat awal sudah terlihat, jadi tidak dihitung dibuka.
      await tester.tap(word(112, 1, 2));
      await tester.pumpAndSettle();
      expect(find.text('Lanjutkan dari ayat pertama'), findsOneWidget);

      await tester.tap(find.text('Selesai'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Catat sudah murajaah'));
      await tester.pumpAndSettle();
      expect(
        app
            .read(quranProgressProvider)
            .requireValue
            .marksOf(MarkKind.murajaah, 112),
        {0: '2027-01-01'},
      );
    });

    testWidgets('pengaturan mengubah bagian dan petunjuk', (tester) async {
      await pump(
        tester,
        const MemorizeScreen(initialPage: 604, scope: MemorizeScope.page()),
      );
      expect(find.text('Hafalan halaman 604'), findsOneWidget);
      await tester.tap(find.text('Kata awal'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Pengaturan hafalan'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Surah Al-Ikhlas'));
      await tester.tap(find.text('2 kata'));
      await tester.tap(find.text('10×'));
      await tester.tap(find.text('Tampilkan terjemahan saat ayat dibuka'));
      await tester.pumpAndSettle();
      await tester.tapAt(const Offset(20, 20));
      await tester.pumpAndSettle();

      expect(find.text('Hafalan Al-Ikhlas'), findsOneWidget);
      expect(find.text('Ulang 10×'), findsOneWidget);
      expect(word(112, 2, 2), findsOneWidget);
      expect(word(112, 3, 4), findsNothing);
      expect(
        find.text('Terjemahan ayat yang Anda buka tampil di sini.'),
        findsOneWidget,
      );
    });

    testWidgets('dibuka dari mushaf dan tidak dihitung khatam', (tester) async {
      final app = await pump(tester, const QuranReaderScreen(initialPage: 604));
      await tester.tap(find.text('Hafalan'));
      await tester.pumpAndSettle();
      expect(find.text('Hafalan halaman 604'), findsOneWidget);
      await tester.pump(QuranReaderScreen.readAfter * 3);
      app.read(quranProgressProvider);
      await tester.pumpAndSettle();
      expect(
        app.read(quranProgressProvider).requireValue.groupsOf(MarkKind.khatam),
        isEmpty,
      );
    });

    testWidgets('waktu menghafal tidak ikut dihitung setelah kembali membaca', (
      tester,
    ) async {
      final app = await pump(tester, const QuranReaderScreen(initialPage: 604));
      app.listen(quranProgressProvider, (_, _) {});
      bool isCounted() => app
          .read(quranProgressProvider)
          .requireValue
          .groupsOf(MarkKind.khatam)
          .isNotEmpty;

      await tester.pump(const Duration(seconds: 15));
      await tester.tap(find.text('Hafalan'));
      await tester.pumpAndSettle();
      await tester.pump(const Duration(seconds: 65));
      await tester.tap(find.byTooltip('Tutup mode hafalan'));
      await tester.pumpAndSettle();
      await tester.pump(const Duration(seconds: 18));
      expect(isCounted(), isFalse);
      await tester.pump(const Duration(seconds: 3));
      await tester.pumpAndSettle();
      expect(isCounted(), isTrue);
    });

    testWidgets('ayat yang dihafal digulir ke layar jika tidak muat', (
      tester,
    ) async {
      await pump(
        tester,
        MemorizeVersesScreen(scope: MemorizeScope.surah(_surah(114))),
      );
      tester.view.physicalSize = const Size(1080, 950);
      await tester.pumpAndSettle();
      final page = tester.getRect(find.byType(PageView));
      final firstLine = tester.getCenter(word(114, 1, 3).last);
      expect(page.contains(firstLine), isTrue);
      expect(page.contains(tester.getCenter(word(112, 2, 2))), isFalse);
      // Mushafnya tetap di halaman yang sama.
      expect(find.text('Hafalan An-Nas'), findsOneWidget);
      expect(
        tester.widget<PageView>(find.byType(PageView)).controller!.page,
        603,
      );
    });

    testWidgets('murottal biasa berhenti saat mode hafalan dibuka', (
      tester,
    ) async {
      final app = await pump(tester, const Text('Kosong'));
      app.listen(quranAudioProvider, (_, _) {});
      unawaited(app.read(quranAudioProvider.notifier).playFrom(_surah(1), 1));
      await tester.pumpAndSettle();
      expect(engine.playing, isTrue);

      tester
          .state<NavigatorState>(find.byType(Navigator))
          .push(
            MaterialPageRoute<void>(
              builder: (_) =>
                  MemorizeVersesScreen(scope: MemorizeScope.surah(_surah(112))),
            ),
          );
      await tester.pumpAndSettle();
      expect(app.read(quranAudioProvider), isNull);
      expect(engine.playing, isFalse);
    });

    testWidgets('"Lanjut" di Tahfidz membuka jatah hari ini', (tester) async {
      final app = await pump(tester, const ProgressScreen());
      await app
          .read(quranProgressProvider.notifier)
          .setTahfidzTarget(
            scope: TahfidzScope.juz,
            number: 30,
            fromLast: true,
            dailyVerses: 3,
          );
      await tester.tap(find.text('Tahfidz'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Lanjut An-Nas ayat 1'));
      await tester.pumpAndSettle();
      expect(find.text('Hafalan An-Nas'), findsOneWidget);
      await tester.tap(find.byIcon(AppIcons.gear));
      await tester.pumpAndSettle();
      expect(find.text('Ayat 1 sampai 3'), findsOneWidget);
    });

    testWidgets('muat di layar kecil dengan huruf besar', (tester) async {
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await pump(tester, const QuranReaderScreen(initialPage: 604));
      tester.view.physicalSize = const Size(320 * 2, 568 * 2);
      tester.view.devicePixelRatio = 2;
      await tester.pumpAndSettle();
      await tester.tap(find.text('Hafalan'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Tertutup'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Pengaturan hafalan'));
      await tester.pumpAndSettle();
      Navigator.of(tester.element(find.text('Pengaturan hafalan'))).pop();
      await tester.pumpAndSettle();
      await tester.tap(find.text('Selesai'));
      await tester.pumpAndSettle();
      expect(find.text('Lanjut berlatih'), findsOneWidget);
    });
  });
}
