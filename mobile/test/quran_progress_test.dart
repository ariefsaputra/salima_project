import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:salima/core/account/google_identity.dart';
import 'package:salima/core/network/api_client.dart';
import 'package:salima/core/network/api_exception.dart';
import 'package:salima/core/storage/json_cache.dart';
import 'package:salima/core/storage/secure_store.dart';
import 'package:salima/core/theme/app_theme.dart';
import 'package:salima/features/profile/account_controller.dart';
import 'package:salima/features/progress/data/khatam_progress.dart';
import 'package:salima/features/progress/data/progress_targets.dart';
import 'package:salima/features/progress/data/quran_progress.dart';
import 'package:salima/features/progress/data/tahfidz_progress.dart';
import 'package:salima/features/progress/presentation/progress_screen.dart';
import 'package:salima/features/progress/presentation/quran_progress_provider.dart';
import 'package:salima/features/quran/data/models/surah.dart';
import 'package:salima/features/quran/presentation/providers/quran_audio_provider.dart';
import 'package:salima/features/quran/presentation/providers/quran_provider.dart';
import 'package:salima/features/quran/presentation/screens/quran_reader_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support.dart';

final _surahs = [
  for (final json in (readFixture('chapters')! as Map)['chapters'] as List)
    Surah.fromJson(json as Map<String, dynamic>),
];

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late FakeBackend backend;
  late MemorySecureStore secure;
  late DateTime now;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    backend = FakeBackend();
    secure = MemorySecureStore();
    now = DateTime(2027, 1, 1, 21);
  });

  ProviderContainer container() => ProviderContainer(
    overrides: [
      apiClientProvider.overrideWithValue(backend.client),
      jsonCacheProvider.overrideWithValue(MemoryCache()),
      secureStoreProvider.overrideWithValue(secure),
      googleIdentityProvider.overrideWithValue(FakeGoogleIdentity()),
      mushafFontLoaderProvider.overrideWithValue(BundledFontsOnly()),
      quranAudioEngineProvider.overrideWithValue(FakeAudioEngine()),
      clockProvider.overrideWithValue(() => now),
    ],
  );

  QuranProgressNotifier notifierOf(ProviderContainer app) =>
      app.read(quranProgressProvider.notifier);
  QuranProgress stateOf(ProviderContainer app) =>
      app.read(quranProgressProvider).requireValue;
  Set<int> pagesOf(ProviderContainer app, [int khatam = 1]) =>
      stateOf(app).marksOf(MarkKind.khatam, khatam).keys.toSet();

  group('sinkronisasi', () {
    /// Aplikasi yang baru dibuka dengan isi HP yang ada.
    Future<ProviderContainer> open() async {
      final app = container();
      addTearDown(app.dispose);
      await app.read(quranProgressProvider.future);
      await notifierOf(app).sync();
      return app;
    }

    test('yang belum punya progres tidak menghubungi server', () async {
      await open();
      expect(backend.requests, isEmpty);
    });

    test('progres offline tetap ada dan terkirim kemudian', () async {
      backend.offline = true;
      final first = await open();
      await notifierOf(first).markPageRead(5);
      await notifierOf(first).setKhatamTarget(7);
      await notifierOf(first).mark(MarkKind.tahfidz, 114, [1, 2]);
      await notifierOf(first).sync();
      expect(stateOf(first).syncFailed, isTrue);
      first.dispose();

      backend.offline = false;
      final second = await open();
      expect(pagesOf(second), {5});
      expect(stateOf(second).khatamTarget!.dailyPages, 7);
      expect(stateOf(second).hasPending, isFalse);
      expect(backend.progress['token-1']!.marks, hasLength(3));

      // HP yang dikosongkan mengambilnya lagi dari server.
      SharedPreferences.setMockInitialValues({});
      final third = await open();
      expect(pagesOf(third), {5});
      expect(stateOf(third).marksOf(MarkKind.tahfidz, 114).keys, {1, 2});
      expect(stateOf(third).khatamTarget!.dailyPages, 7);
    });

    test('lebih dari 500 perubahan dikirim bertahap', () async {
      final app = await open();
      await notifierOf(app).mark(MarkKind.khatam, 1, [
        for (var page = 1; page <= 604; page++) page,
      ]);
      await notifierOf(app).sync();

      expect(backend.progress['token-1']!.marks, hasLength(604));
      expect(pagesOf(app), hasLength(604));
      expect(KhatamProgress(stateOf(app), today: now).number, 2);

      await notifierOf(app).markPageRead(1);
      expect(pagesOf(app, 2), {1});
    });

    test('tanda yang dibuat saat sinkronisasi berjalan tidak hilang', () async {
      final app = await open();
      backend.beforeSyncReply = () async {
        backend.beforeSyncReply = null;
        await notifierOf(app).mark(MarkKind.khatam, 1, [5], isMarked: false);
        await notifierOf(app).setKhatamTarget(4);
      };
      await notifierOf(app).markPageRead(5);
      await notifierOf(app).sync();

      expect(pagesOf(app), isEmpty);
      expect(stateOf(app).khatamTarget!.dailyPages, 4);
      expect(stateOf(app).hasPending, isFalse);
      expect(backend.progress['token-1']!.targets['khatam']!['daily_pages'], 4);
    });

    test('jam HP yang dimundurkan tidak membatalkan perubahan baru', () async {
      final app = await open();
      await notifierOf(app).markPageRead(5);
      await notifierOf(app).sync();

      now = now.subtract(const Duration(days: 2));
      await notifierOf(app).mark(MarkKind.khatam, 1, [5], isMarked: false);
      await notifierOf(app).sync();
      expect(pagesOf(app), isEmpty);
    });

    test('token yang ditolak diganti dan semua progres dikirim lagi', () async {
      final app = await open();
      await notifierOf(app).markPageRead(5);
      await notifierOf(app).setKhatamTarget(7);
      await notifierOf(app).sync();

      backend.accounts.clear();
      now = now.add(const Duration(minutes: 1));
      await notifierOf(app).markPageRead(6);
      await notifierOf(app).sync();
      expect(backend.progress['token-2']!.marks, hasLength(2));
      expect(backend.progress['token-2']!.targets, contains('khatam'));
    });

    test('masuk dengan Google memakai hasil penggabungan server', () async {
      final app = await open();
      await notifierOf(app).markPageRead(5);
      final account = await app
          .read(accountControllerProvider.notifier)
          .signIn();

      // Tidak dikirim ulang: nomor khatamnya bisa sudah berubah di server.
      expect(account.google, isNotNull);
      expect(backend.progress.keys, [account.token]);
      expect(pagesOf(app), {5});

      backend.failing['/me/quran/progress/sync'] = (500, {'success': false});
      await expectLater(
        app.read(accountControllerProvider.notifier).signOut(),
        throwsA(isA<ApiException>()),
      );
      expect(pagesOf(app), {5});

      backend.failing.clear();
      await app.read(accountControllerProvider.notifier).signOut();
      expect(stateOf(app).isEmpty, isTrue);
    });

    test('data rusak di HP tidak menggagalkan layar', () async {
      SharedPreferences.setMockInitialValues({'salima_quran_progress': '{'});
      expect(stateOf(await open()).isEmpty, isTrue);
    });
  });

  QuranProgress marked(
    MarkKind kind,
    int group,
    Iterable<int> items,
    String date, [
    QuranProgress? on,
  ]) => (on ?? QuranProgress()).withMarks(
    kind,
    group,
    items,
    isMarked: true,
    date: date,
    now: DateTime.utc(2027),
  );

  Iterable<int> range(int from, int to) =>
      Iterable.generate(to - from + 1, (index) => from + index);

  group('hitungan khatam', () {
    test('sesuai contoh di desain', () {
      var progress = marked(MarkKind.khatam, 1, range(1, 181), '2026-12-03');
      progress = marked(
        MarkKind.khatam,
        1,
        range(182, 186),
        '2027-01-01',
        progress,
      ).withKhatamTarget(7, now);
      final khatam = KhatamProgress(progress, today: now);

      expect(khatam.readCount, 186);
      expect(khatam.percent, 31);
      expect(khatam.finishedJuz, 9);
      expect(khatam.todayCount, 5);
      expect(khatam.finishesOn, DateTime(2027, 3, 2));
      expect(khatam.nextPage(186), 187);
      expect(khatam.nextPage(600), 600);
      expect(khatam.week.map((day) => day.count), [0, 0, 0, 0, 0, 0, 5]);
      expect(khatam.history.single.finishedOn, isNull);
    });

    test('khatam yang selesai pindah ke riwayat', () {
      var progress = marked(MarkKind.khatam, 1, range(1, 603), '2026-12-03');
      expect(KhatamProgress(progress, today: now).percent, 99);

      progress = marked(MarkKind.khatam, 1, [604], '2026-12-20', progress);
      final khatam = KhatamProgress(progress, today: now);
      expect(khatam.number, 2);
      expect(khatam.readCount, 0);
      expect(khatam.nextPage(604), 604);
      expect(khatam.history, [
        (number: 1, startedOn: '2026-12-03', finishedOn: '2026-12-20'),
      ]);
    });

    test('halaman 30 juz berjumlah 604', () {
      expect([
        for (final juz in range(1, 30)) ...KhatamProgress.pagesOfJuz(juz),
      ], range(1, 604));
    });
  });

  group('hitungan tahfidz', () {
    TahfidzProgress tahfidz(
      QuranProgress progress, {
      TahfidzScope scope = TahfidzScope.juz,
      int? number = 30,
      bool fromLast = true,
    }) => TahfidzProgress(
      progress,
      target: TahfidzTarget(
        scope: scope,
        number: number,
        fromLast: fromLast,
        dailyVerses: 5,
        updatedAt: now,
      ),
      surahs: _surahs,
      today: now,
    );

    test('sesuai contoh di desain', () {
      var progress = QuranProgress();
      for (final surah in _surahs.skip(99)) {
        progress = marked(
          MarkKind.tahfidz,
          surah.number,
          range(1, surah.numberOfAyahs),
          '2026-12-20',
          progress,
        );
      }
      progress = marked(MarkKind.tahfidz, 99, [1, 2], '2026-12-31', progress);
      progress = marked(
        MarkKind.tahfidz,
        99,
        [3, 4, 5],
        '2027-01-01',
        progress,
      );
      final result = tahfidz(progress);

      expect(result.totalVerses, 564);
      expect(result.parts, hasLength(37));
      expect(result.memorizedCount, 95);
      expect(result.percent, 17);
      expect(result.finishedSurahs, 15);
      expect(result.todayCount, 3);
      expect(result.finishesOn, DateTime(2027, 4, 5));
      expect(result.next!.part.surah.nameLatin, 'Az-Zalzalah');
      expect(result.next!.ayah, 6);
    });

    test('semua juz bersama-sama memuat seluruh ayat', () {
      final total = [
        for (final juz in range(1, 30))
          tahfidz(QuranProgress(), number: juz).totalVerses,
      ].reduce((a, b) => a + b);
      expect(total, 6236);
      expect(
        tahfidz(
          QuranProgress(),
          scope: TahfidzScope.quran,
          number: null,
        ).totalVerses,
        6236,
      );
      // Juz 2 hanya sebagian Al-Baqarah.
      final part = tahfidz(QuranProgress(), number: 2).parts.single;
      expect((part.firstAyah, part.lastAyah), (142, 252));
    });

    test('murajaah mengurutkan yang paling lama belum diulang', () {
      var progress = marked(MarkKind.tahfidz, 112, [1], '2026-12-01');
      progress = marked(MarkKind.tahfidz, 113, [1], '2026-12-28', progress);
      progress = marked(MarkKind.tahfidz, 114, [1], '2026-12-01', progress);
      progress = marked(MarkKind.murajaah, 112, [0], '2026-12-31', progress);
      progress = marked(MarkKind.murajaah, 114, [0], '2027-01-01', progress);

      expect(
        tahfidz(progress).reviews.map(
          (item) => (item.surah.number, item.daysAgo, item.wasReviewed),
        ),
        [(113, 4, false), (112, 1, true)],
      );
    });
  });

  group('layar', () {
    Future<ProviderContainer> pump(WidgetTester tester, Widget home) async {
      tester.view.physicalSize = const Size(1080, 2340);
      tester.view.devicePixelRatio = 2.75;
      addTearDown(tester.view.reset);

      final app = container();
      addTearDown(app.dispose);
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: app,
          child: MaterialApp(theme: AppTheme.light, home: home),
        ),
      );
      await tester.pumpAndSettle();
      return app;
    }

    Future<void> tap(WidgetTester tester, Finder finder) async {
      await tester.scrollUntilVisible(
        finder,
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      await tester.tap(finder);
      await tester.pumpAndSettle();
    }

    testWidgets('halaman dihitung setelah terbuka 20 detik', (tester) async {
      final app = await pump(tester, const QuranReaderScreen(initialPage: 1));
      await app.read(quranProgressProvider.future);

      await tester.pump(const Duration(seconds: 10));
      expect(pagesOf(app), isEmpty);

      // Waktu di aplikasi lain tidak ikut dihitung.
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
      await tester.pump(const Duration(seconds: 30));
      expect(pagesOf(app), isEmpty);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);

      await tester.pump(const Duration(seconds: 21));
      await tester.pumpAndSettle();
      expect(pagesOf(app), {1});
    });

    testWidgets('halaman dari hasil pencarian tidak dihitung', (tester) async {
      final app = await pump(
        tester,
        const QuranReaderScreen.lookup(initialPage: 1, verse: (1, 1)),
      );
      await app.read(quranProgressProvider.future);
      await tester.pump(const Duration(seconds: 60));
      expect(pagesOf(app), isEmpty);
    });

    testWidgets('target khatam dipilih lalu juz ditandai', (tester) async {
      final app = await pump(tester, const ProgressScreen());
      expect(find.text('Berapa target mengaji Anda?'), findsOneWidget);

      await tap(tester, find.text('Khatam dalam 2 bulan'));
      await tap(tester, find.text('Mulai'));
      expect(stateOf(app).khatamTarget!.dailyPages, 11);
      expect(find.text('Mulai baca, halaman 1'), findsOneWidget);

      await tap(tester, find.text('30'));
      expect(find.text('Juz 30'), findsOneWidget);
      await tester.tap(find.text('582'));
      await tester.pumpAndSettle();
      expect(pagesOf(app), {582});
      expect(find.text('1 dari 23 halaman'), findsOneWidget);
      expect(find.text('Buka mushaf di halaman 583'), findsOneWidget);

      await tester.tap(find.text('Tandai seluruh juz 30'));
      await tester.pumpAndSettle();
      expect(pagesOf(app), hasLength(23));
      await tester.tap(find.text('Hapus semua tanda di juz 30'));
      await tester.pumpAndSettle();
      expect(pagesOf(app), isEmpty);
    });

    testWidgets('target sendiri menolak angka yang tidak masuk akal', (
      tester,
    ) async {
      final app = await pump(tester, const ProgressScreen());
      await tap(tester, find.text('Tentukan sendiri'));
      await tester.enterText(find.byType(TextField), '0');
      await tester.tap(find.text('Pilih'));
      await tester.pumpAndSettle();
      expect(find.text('Isi angka 1 sampai 604.'), findsOneWidget);

      await tester.enterText(find.byType(TextField), '2');
      await tester.tap(find.text('Pilih'));
      await tester.pumpAndSettle();
      expect(find.text('2 halaman sehari'), findsOneWidget);
      await tap(tester, find.text('Mulai'));
      expect(stateOf(app).khatamTarget!.dailyPages, 2);
    });

    testWidgets('hafalan ditandai lalu diulang besoknya', (tester) async {
      final app = await pump(tester, const ProgressScreen());
      await tester.tap(find.text('Tahfidz'));
      await tester.pumpAndSettle();
      await tap(tester, find.text('Mulai'));
      expect(find.text('0 dari 37 surah sudah hafal'), findsOneWidget);

      expect(find.text('Lanjut An-Nas ayat 1'), findsOneWidget);
      await tap(tester, find.text('An-Nas'));
      await tester.tap(find.text('Tandai seluruh surah ini'));
      await tester.pumpAndSettle();
      await tester.tapAt(const Offset(20, 20));
      await tester.pumpAndSettle();
      await tester.drag(find.byType(ListView), const Offset(0, 2000));
      await tester.pumpAndSettle();
      expect(find.text('1 dari 37 surah sudah hafal'), findsOneWidget);
      expect(find.text('Lanjut Al-Falaq ayat 1'), findsOneWidget);
      expect(
        find.text('Semua hafalan sudah diulang hari ini.'),
        findsOneWidget,
      );

      now = now.add(const Duration(days: 1));
      await notifierOf(app).mark(MarkKind.tahfidz, 113, [1]);
      await tester.pumpAndSettle();
      expect(find.text('Dihafal kemarin'), findsOneWidget);

      await tap(tester, find.text('Sudah'));
      expect(stateOf(app).marksOf(MarkKind.murajaah, 114), {0: '2027-01-02'});
      await tester.tap(find.text('Urungkan'));
      await tester.pumpAndSettle();
      expect(stateOf(app).marksOf(MarkKind.murajaah, 114), isEmpty);
    });

    testWidgets('huruf besar tidak membuat layar meluap', (tester) async {
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final app = await pump(tester, const ProgressScreen());
      await notifierOf(app).setKhatamTarget(7);
      await notifierOf(app).markPageRead(1);
      await notifierOf(app).setTahfidzTarget(
        scope: TahfidzScope.quran,
        number: null,
        fromLast: false,
        dailyVerses: 5,
      );
      await notifierOf(app).mark(MarkKind.tahfidz, 1, [1], date: '2026-12-20');
      await tester.pumpAndSettle();
      await tester.drag(find.byType(ListView), const Offset(0, -2000));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Tahfidz'));
      await tester.pumpAndSettle();
      await tap(tester, find.text('Al-Baqarah'));
      expect(find.text('Tandai seluruh surah ini'), findsOneWidget);
    });
  });
}
