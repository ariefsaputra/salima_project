import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:salima/core/account/google_identity.dart';
import 'package:salima/core/network/api_client.dart';
import 'package:salima/core/storage/json_cache.dart';
import 'package:salima/core/storage/secure_store.dart';
import 'package:salima/core/theme/app_theme.dart';
import 'package:salima/core/widgets/entrance.dart';
import 'package:salima/core/widgets/loaded_fade.dart';
import 'package:salima/features/home/presentation/home_screen.dart';
import 'package:salima/features/home/presentation/providers/daily_ayah_provider.dart';
import 'package:salima/features/home/presentation/widgets/prayer_time_card.dart';
import 'package:salima/features/hijri/hijri_calendar_screen.dart';
import 'package:salima/features/intro/intro_screen.dart';
import 'package:salima/features/intro/intro_store.dart';
import 'package:salima/features/prayer/data/models/prayer_city.dart';
import 'package:salima/features/prayer/data/models/prayer_schedule.dart';
import 'package:salima/features/prayer/data/models/prayer_time_entry.dart';
import 'package:salima/features/prayer/data/repositories/prayer_city_finder.dart';
import 'package:salima/features/prayer/presentation/providers/hijri_date_provider.dart';
import 'package:salima/features/prayer/presentation/providers/prayer_location_provider.dart';
import 'package:salima/features/prayer/presentation/providers/prayer_provider.dart';
import 'package:salima/features/profile/account_photo.dart';
import 'package:salima/features/quran/data/repositories/last_read_repository.dart';
import 'package:salima/features/quran/presentation/providers/quran_audio_provider.dart';
import 'package:salima/features/quran/presentation/providers/quran_provider.dart';
import 'package:salima/features/quran/presentation/providers/recitation_download_provider.dart';
import 'package:salima/features/quran/presentation/screens/quran_reader_screen.dart';
import 'package:salima/features/quran/presentation/widgets/mushaf_page_view.dart';
import 'package:salima/features/shell/main_shell.dart';
import 'package:salima/features/splash/splash_screen.dart';
import 'package:salima/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support.dart';

const _schedule = PrayerSchedule(
  city: 'KOTA KEDIRI',
  province: 'JAWA TIMUR',
  date: '2026-12-29',
  dateLabel: '',
  imsak: '03:40',
  subuh: '03:50',
  terbit: '05:15',
  dhuha: '05:45',
  dzuhur: '11:40',
  ashar: '15:05',
  maghrib: '17:55',
  isya: '19:10',
);

void main() {
  late FakeBackend backend;
  late FakeAudioEngine audio;
  late MemoryIntroStore intro;
  late FakeGoogleIdentity google;
  late FakeDeviceLocation location;

  setUpAll(() async {
    for (final (family, asset) in [
      ('QcfPage1', 'quran/qcf_v2/p1.ttf'),
      ('UthmanicHafs', 'quran/uthmanic_hafs/Uthmanic_hafs.ttf'),
      ('Inter', 'Inter-Regular.ttf'),
      ('NotoNaskhArabic', 'NotoNaskhArabic-Regular.ttf'),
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
    audio = FakeAudioEngine();
    intro = MemoryIntroStore();
    google = FakeGoogleIdentity();
    location = FakeDeviceLocation()
      ..at = (latitude: -7.8166, longitude: 112.0118);
  });

  Future<void> pumpApp(WidgetTester tester, {Widget? home}) async {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 2.75;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          apiClientProvider.overrideWithValue(backend.client),
          jsonCacheProvider.overrideWithValue(MemoryCache()),
          secureStoreProvider.overrideWithValue(MemorySecureStore()),
          introStoreProvider.overrideWithValue(intro),
          googleIdentityProvider.overrideWithValue(google),
          mushafFontLoaderProvider.overrideWithValue(BundledFontsOnly()),
          quranAudioEngineProvider.overrideWithValue(audio),
          recitationStoreProvider.overrideWithValue(MemoryRecitationStore()),
          deviceLocationProvider.overrideWithValue(location),
          prayerCityFinderProvider.overrideWithValue(_KediriFinder()),
          todayPrayerScheduleProvider.overrideWith((ref) async => _schedule),
          hijriDateProvider.overrideWith((ref) async => '20 Rajab 1448 H'),
        ],
        child: home == null
            ? const SalimaApp()
            : MaterialApp(theme: AppTheme.light, home: home),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> openFromHome(WidgetTester tester, String label) async {
    await tester.ensureVisible(find.text(label));
    await tester.pumpAndSettle();
    await tester.tap(find.text(label));
    await tester.pumpAndSettle();
  }

  Future<void> openTab(WidgetTester tester, String label) async {
    await tester.tap(
      find.descendant(
        of: find.byType(NavigationBar),
        matching: find.text(label),
      ),
    );
    await tester.pumpAndSettle();
  }

  /// Menu di balik "Lainnya".
  Future<void> openFromMore(WidgetTester tester, String label) async {
    await openFromHome(tester, 'Lainnya');
    await tester.tap(find.text(label));
    await tester.pumpAndSettle();
  }

  Finder textContaining(String text) => find.textContaining(text);

  testWidgets('aplikasi terbuka dari splash ke Home', (tester) async {
    await pumpApp(tester);
    expect(find.byType(SplashScreen), findsOneWidget);

    await tester.pump(const Duration(seconds: 4));
    await tester.pumpAndSettle();

    expect(find.byType(HomeScreen), findsOneWidget);
    expect(textContaining('Kota Kediri'), findsOneWidget);
  });

  Future<void> openIntro(WidgetTester tester) async {
    intro.done = false;
    await pumpApp(tester);
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();
    expect(find.byType(IntroScreen), findsOneWidget);
  }

  testWidgets('perkenalan digeser sekali saja setelah dipasang', (
    tester,
  ) async {
    await openIntro(tester);
    for (final title in ['Dekat dengan', 'Jaga Salat', 'Dzikir & Doa']) {
      expect(textContaining(title), findsOneWidget);
      await tester.fling(find.byType(PageView), const Offset(-300, 0), 1000);
      await tester.pumpAndSettle();
    }

    // Tombol kembali menuju halaman sebelumnya, bukan keluar.
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(textContaining('Dzikir & Doa'), findsOneWidget);
    await tester.tap(find.text('Lanjut'));
    await tester.pumpAndSettle();

    // Izin lokasi baru diminta setelah perkenalan selesai.
    expect(location.asked, isEmpty);
    expect(intro.done, isFalse);
    await tester.tap(find.text('Mulai tanpa akun'));
    await tester.pumpAndSettle();
    expect(find.byType(HomeScreen), findsOneWidget);
    expect(location.asked, [true]);
    expect(backend.accounts, isEmpty);
    expect(intro.done, isTrue);

    // Dibuka lagi: langsung ke Beranda.
    await tester.pumpWidget(const SizedBox());
    await pumpApp(tester);
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();
    expect(find.byType(IntroScreen), findsNothing);
    expect(find.byType(HomeScreen), findsOneWidget);
  });

  testWidgets('masuk dari perkenalan', (tester) async {
    await openIntro(tester);
    await tester.tap(find.text('Lewati'));
    await tester.pumpAndSettle();

    google.idToken = null;
    await tester.tap(find.text('Masuk dengan Google'));
    await tester.pumpAndSettle();
    expect(find.text('Login Google dibatalkan.'), findsOneWidget);
    expect(find.byType(IntroScreen), findsOneWidget);
    expect(intro.done, isFalse);

    google.idToken = 'id-budi';
    await tester.tap(find.text('Masuk dengan Google'));
    await tester.pumpAndSettle();
    expect(find.text('Login berhasil'), findsOneWidget);
    expect(find.text('Masuk sebagai Budi.'), findsOneWidget);
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    expect(find.byType(IntroScreen), findsNothing);
    expect(find.byType(HomeScreen), findsOneWidget);
    expect(intro.done, isTrue);
  });

  testWidgets('perkenalan muat di layar kecil dengan huruf besar', (
    tester,
  ) async {
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await openIntro(tester);
    for (final size in const [Size(880, 1500), Size(2340, 1080)]) {
      tester.view.physicalSize = size;
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text('Lanjut').hitTestable(), findsOneWidget);
    }
    await tester.tap(find.text('Lewati'));
    await tester.pumpAndSettle();
    expect(find.text('Mulai tanpa akun').hitTestable(), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('surah dibuka dari daftar lalu tercatat di Home', (tester) async {
    await pumpApp(tester, home: const MainShell());
    await openTab(tester, 'Al-Qur\'an');
    await tester.tap(find.byTooltip('Cari ayat atau surah'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'an nas');
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    await tester.tap(find.text('An-Nas'));
    await tester.pumpAndSettle();
    expect(find.text('Surah belum tersedia'), findsOneWidget);
    await tester.tap(find.byTooltip('Buka di mushaf'));
    await tester.pumpAndSettle();

    expect(find.text('Al-Ikhlas – An-Nas'), findsOneWidget);
    expect(find.text('Juz 30 · Halaman 604'), findsOneWidget);
    expect(tester.takeException(), isNull);

    Navigator.of(
      tester.element(find.byType(MushafPageView)),
    ).popUntil((route) => route.isFirst);
    await tester.pumpAndSettle();
    await openTab(tester, 'Beranda');

    // Yang tercatat adalah surah yang dipilih, bukan awal halamannya.
    expect(find.text('An-Nas'), findsOneWidget);
    expect(find.text('Ayat 1 • Halaman 604'), findsOneWidget);
  });

  testWidgets('geser halaman dan tandai ayat', (tester) async {
    await pumpApp(tester, home: const MainShell());
    await openFromHome(tester, 'Mulai Baca dari Awal');
    expect(find.text('Al-Fatihah'), findsOneWidget);

    // Mushaf maju dengan menggeser ke kanan.
    await tester.fling(find.byType(PageView), const Offset(300, 0), 1000);
    await tester.pumpAndSettle();
    expect(find.text('Juz 1 · Halaman 2'), findsOneWidget);

    await tester.tap(find.text('هُدٗى').first);
    await tester.pumpAndSettle();
    expect(find.text('Al-Baqarah · Ayat 2'), findsOneWidget);
    expect(textContaining('tidak ada keraguan padanya'), findsOneWidget);
    await tester.tap(find.text('Tandai terakhir dibaca'));
    await tester.pumpAndSettle();

    final saved = await LastReadRepository(backend.client).getLastRead();
    expect((saved!.surahNumber, saved.ayahNumber, saved.pageNumber), (2, 2, 2));
    expect(saved.updatedAt.isUtc, isTrue);
    expect(backend.accounts, hasLength(1));
    expect(backend.lastReads['token-1']!['verse_key'], '2:2');
    expect(backend.lastReads['token-1']!['page_number'], 2);

    // Membuka lagi halaman yang sama tidak menimpa ayat yang ditandai.
    Navigator.of(tester.element(find.byType(PageView))).pop();
    await tester.pumpAndSettle();
    await openFromHome(tester, 'Ayat 2 • Halaman 2');
    expect(
      (await LastReadRepository(backend.client).getLastRead())!.ayahNumber,
      2,
    );
  });

  testWidgets('bookmark disimpan, dibuka, dihapus, dan diurungkan', (
    tester,
  ) async {
    await pumpApp(tester, home: const MainShell());
    expect(find.text('1'), findsNothing);
    // Membuka aplikasi saja tidak membuat akun di server.
    expect(backend.accounts, isEmpty);

    await openFromHome(tester, 'Mulai Baca dari Awal');
    await tester.fling(find.byType(PageView), const Offset(300, 0), 1000);
    await tester.pumpAndSettle();
    await tester.tap(find.text('هُدٗى').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Simpan bookmark'));
    await tester.pumpAndSettle();

    expect(find.text('Ayat disimpan ke bookmark.'), findsOneWidget);
    expect(
      tester
          .widget<MushafPageView>(find.byType(MushafPageView))
          .bookmarkedVerses,
      {'2:2'},
    );
    expect(backend.bookmarksOf('token-1'), {'2:2'});

    Navigator.of(tester.element(find.byType(PageView))).pop();
    await tester.pumpAndSettle();
    expect(find.text('1'), findsOneWidget);

    await openTab(tester, 'Profil');
    await openFromHome(tester, 'Bookmark');
    expect(find.text('Al-Baqarah · Ayat 2'), findsOneWidget);
    expect(find.text('Halaman 2'), findsOneWidget);
    expect(textContaining('tidak ada keraguan padanya'), findsOneWidget);

    await tester.tap(find.text('Al-Baqarah · Ayat 2'));
    await tester.pumpAndSettle();
    expect(find.text('Juz 1 · Halaman 2'), findsOneWidget);
    await tester.tap(find.text('هُدٗى').first);
    await tester.pumpAndSettle();
    expect(find.text('Hapus bookmark'), findsOneWidget);
    Navigator.of(tester.element(find.text('Hapus bookmark'))).pop();
    await tester.pumpAndSettle();
    Navigator.of(tester.element(find.byType(PageView))).pop();
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Hapus bookmark Al-Baqarah · Ayat 2'));
    await tester.pumpAndSettle();
    expect(find.text('Belum ada bookmark'), findsOneWidget);
    expect(backend.bookmarksOf('token-1'), isEmpty);

    await tester.tap(find.text('Urungkan'));
    await tester.pumpAndSettle();
    expect(find.text('Al-Baqarah · Ayat 2'), findsOneWidget);
    expect(backend.bookmarksOf('token-1'), {'2:2'});
  });

  testWidgets('bookmark dari detail surah saat server mati', (tester) async {
    backend.failing['/auth/guest'] = (503, {'success': false});
    await pumpApp(tester, home: const MainShell());
    await openTab(tester, 'Al-Qur\'an');
    await tester.tap(find.text('Al-Baqarah'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Simpan bookmark ayat 1'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Hapus bookmark ayat 1'), findsOneWidget);

    Navigator.of(
      tester.element(find.text('Madaniyah · 286 Ayat')),
    ).popUntil((route) => route.isFirst);
    await tester.pumpAndSettle();
    await openTab(tester, 'Profil');
    await openFromHome(tester, 'Bookmark');
    expect(textContaining('tersimpan di HP'), findsOneWidget);

    // Tarik untuk mencoba lagi.
    backend.failing.clear();
    await tester.fling(
      find.text('Al-Baqarah · Ayat 1'),
      const Offset(0, 400),
      1000,
    );
    await tester.pumpAndSettle();
    expect(textContaining('tersimpan di HP'), findsNothing);
    expect(backend.bookmarksOf('token-1'), {'2:1'});
  });

  testWidgets('detail surah menampilkan terjemahan', (tester) async {
    await pumpApp(tester, home: const MainShell());
    await openTab(tester, 'Al-Qur\'an');
    await tester.tap(find.text('Al-Baqarah'));
    await tester.pumpAndSettle();
    expect(find.text('Madaniyah · 286 Ayat'), findsOneWidget);

    await tester.scrollUntilVisible(
      textContaining('tidak ada keraguan padanya'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.scrollUntilVisible(
      find.byTooltip('Buka ayat 6 di mushaf'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Buka ayat 6 di mushaf'));
    await tester.pumpAndSettle();

    expect(find.text('Juz 1 · Halaman 3'), findsOneWidget);
    expect(
      (await LastReadRepository(backend.client).getLastRead())!.ayahNumber,
      6,
    );
  });

  testWidgets('juz membuka mushaf di awal juz', (tester) async {
    await pumpApp(tester, home: const MainShell());
    await openTab(tester, 'Al-Qur\'an');
    await tester.tap(find.text('Juz'));
    await tester.pumpAndSettle();
    expect(find.text('Mulai Al-Baqarah ayat 142'), findsOneWidget);

    await tester.tap(find.text('Juz 1'));
    await tester.pumpAndSettle();
    expect(find.text('Juz 1 · Halaman 1'), findsOneWidget);
  });

  testWidgets('halaman gagal dimuat dapat dicoba lagi', (tester) async {
    backend.offline = true;
    await pumpApp(tester, home: const MainShell());
    await openFromMore(tester, 'Buka Mushaf');
    expect(textContaining('Tidak dapat terhubung'), findsOneWidget);

    backend.offline = false;
    await tester.tap(find.text('Coba lagi'));
    await tester.pumpAndSettle();
    expect(find.byType(MushafPageView), findsOneWidget);
  });

  testWidgets('halaman yang belum ada di server dijelaskan', (tester) async {
    backend.pages.clear();
    await pumpApp(tester, home: const MainShell());
    await openFromMore(tester, 'Buka Mushaf');

    expect(find.text('Halaman 1 belum tersedia'), findsOneWidget);
    expect(await LastReadRepository(backend.client).getLastRead(), isNull);
  });

  testWidgets('mushaf dapat digulir saat layar lanskap', (tester) async {
    SharedPreferences.setMockInitialValues({
      'salima_last_read':
          '{"surahNumber":2,"ayahNumber":6,"surahName":"Al-Baqarah",'
          '"pageNumber":3,"updatedAt":"2026-12-29T00:00:00Z"}',
    });
    await pumpApp(tester, home: const MainShell());
    await openFromMore(tester, 'Buka Mushaf');
    tester.view.physicalSize = const Size(2340, 1080);
    await tester.pumpAndSettle();

    final position = tester
        .state<ScrollableState>(
          find.descendant(
            of: find.byType(MushafPageView),
            matching: find.byType(Scrollable),
          ),
        )
        .position;
    expect(position.maxScrollExtent, greaterThan(0));
    expect(tester.takeException(), isNull);
  });

  testWidgets('masuk dan keluar akun Google dari Profil', (tester) async {
    await pumpApp(tester, home: const MainShell());
    await openTab(tester, 'Profil');
    expect(find.text('Tamu'), findsOneWidget);
    expect(find.text('Keluar'), findsNothing);

    await tester.tap(find.text('Masuk dengan Google'));
    await tester.pumpAndSettle();
    expect(find.text('Login berhasil'), findsOneWidget);
    expect(find.text('Masuk sebagai Budi.'), findsOneWidget);
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    expect(find.text('Login berhasil'), findsNothing);
    expect(find.text('budi@gmail.com'), findsOneWidget);
    expect(find.text('Masuk dengan Google'), findsNothing);

    await tester.tap(find.text('Keluar'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Batal'));
    await tester.pumpAndSettle();
    expect(find.text('budi@gmail.com'), findsOneWidget);

    await tester.tap(find.text('Keluar'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ya, keluar'));
    await tester.pumpAndSettle();
    expect(find.text('Tamu'), findsOneWidget);
    expect(find.text('Masuk dengan Google'), findsOneWidget);
  });

  testWidgets('hapus akun dari Profil setelah konfirmasi', (tester) async {
    await pumpApp(tester, home: const MainShell());
    await openTab(tester, 'Profil');
    // Belum ada apa pun di server untuk dihapus.
    expect(find.text('Hapus data tamu'), findsNothing);
    expect(find.text('Hapus akun'), findsNothing);

    await tester.tap(find.text('Masuk dengan Google'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Hapus akun'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Akun budi@gmail.com'), findsOneWidget);
    await tester.tap(find.text('Batal'));
    await tester.pumpAndSettle();
    expect(backend.accounts, hasLength(1));

    await tester.tap(find.text('Hapus akun'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ya, hapus'));
    await tester.pumpAndSettle();
    expect(find.text('Akun Salima sudah dihapus.'), findsOneWidget);
    expect(find.text('Tamu'), findsOneWidget);
    expect(backend.accounts, isEmpty);
  });

  testWidgets('foto Google tampil di menu bawah dan Profil', (tester) async {
    google.photo = (await rootBundle.load(
      'assets/images/google_g.png',
    )).buffer.asUint8List();
    await pumpApp(tester, home: const MainShell());
    await openTab(tester, 'Profil');
    final photos = find.descendant(
      of: find.byType(AccountPhoto),
      matching: find.byType(Image),
    );
    expect(photos, findsNothing);

    await tester.tap(find.text('Masuk dengan Google'));
    await tester.pumpAndSettle();
    // Menu bawah, Profil, dan pop-up.
    expect(photos, findsNWidgets(3));
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    expect(photos, findsNWidgets(2));

    await tester.tap(find.text('Keluar'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ya, keluar'));
    await tester.pumpAndSettle();
    expect(photos, findsNothing);
  });

  testWidgets('pop-up login langsung utuh saat animasi dimatikan', (
    tester,
  ) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await pumpApp(tester, home: const MainShell());
    await openTab(tester, 'Profil');
    await tester.tap(find.text('Masuk dengan Google'));
    for (var i = 0; i < 20 && find.text('OK').evaluate().isEmpty; i++) {
      await tester.pump(const Duration(milliseconds: 10));
    }
    await tester.pump();

    final avatar = find.descendant(
      of: find.byType(AlertDialog),
      matching: find.byType(ScaleTransition),
    );
    for (final part in tester.widgetList<ScaleTransition>(avatar)) {
      expect(part.scale.value, 1);
    }
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    expect(find.text('Login berhasil'), findsNothing);
  });

  testWidgets('kredit font mushaf terlihat dari Home', (tester) async {
    await pumpApp(tester, home: const MainShell());
    await openTab(tester, 'Profil');
    await openFromHome(tester, 'Tentang Aplikasi');

    expect(find.text('Sumber & Lisensi'), findsOneWidget);
    expect(
      find.text('Quran fonts provided by Quran Foundation.'),
      findsOneWidget,
    );
  });

  testWidgets('kartu salat menampilkan kota', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: PrayerTimeCard(
          city: 'KOTA KEDIRI',
          schedule: [PrayerTimeEntry(name: 'Subuh', time: '03:50')],
        ),
      ),
    );
    expect(textContaining('Kota Kediri'), findsOneWidget);
  });

  testWidgets('kartu salat membuka jadwal, lalu kembali ke Beranda', (
    tester,
  ) async {
    await pumpApp(tester, home: const MainShell());
    expect(textContaining('20 Rajab 1448 H'), findsOneWidget);
    await openFromHome(tester, 'Waktu Salat Berikutnya');

    for (final time in ['03:50', '05:15', '11:40', '15:05', '17:55', '19:10']) {
      expect(find.text(time), findsOneWidget);
    }

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(HomeScreen), findsOneWidget);
  });

  testWidgets('menu bawah: Ibadah, Ilmu, lalu kembali ke Beranda', (
    tester,
  ) async {
    await pumpApp(tester, home: const MainShell());
    await openTab(tester, 'Ibadah');
    await tester.tap(find.text('Kalender Hijriah'));
    await tester.pumpAndSettle();
    expect(find.byType(HijriCalendarScreen), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();

    await tester.tap(find.text('Jadwal Salat'));
    await tester.pumpAndSettle();
    expect(find.text('Terbit'), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();

    await openTab(tester, 'Ilmu');
    expect(find.text('Ilmu belum tersedia'), findsOneWidget);

    // Tombol kembali Android tidak langsung menutup aplikasi.
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(HomeScreen), findsOneWidget);
  });

  testWidgets('menu tanpa fitur menjelaskan bahwa belum tersedia', (
    tester,
  ) async {
    await pumpApp(tester, home: const MainShell());
    await openFromHome(tester, 'Ilmu & Artikel');
    expect(find.text('Ilmu & Artikel belum tersedia.'), findsOneWidget);
    expect(find.byType(HomeScreen), findsOneWidget);
  });

  testWidgets('Ayat Hari Ini memakai pengganti jika ayatnya belum ada', (
    tester,
  ) async {
    // Hanya surah 2 yang lengkap, seperti di PRELIVE. Isi ayatnya disalin dari
    // satu ayat pendek; yang diuji hanya nomornya.
    final verses = backend.chapterVerses['2']! as List;
    final sample = (verses.first as Map).cast<String, dynamic>();
    backend.chapterVerses
      ..clear()
      ..['2'] = [
        for (var ayah = 1; ayah <= 286; ayah++)
          {...sample, 'verse_key': '2:$ayah'},
      ];
    await pumpApp(tester, home: const MainShell());

    final label = tester
        .widgetList<Text>(find.textContaining('Al-Baqarah • Ayat '))
        .single
        .data!;
    final ayah = int.parse(label.split(' ').last);
    expect(dailyAyahs, contains((2, ayah)));

    await openFromHome(tester, label);
    expect(find.byType(QuranReaderScreen), findsOneWidget);
    expect(await LastReadRepository(backend.client).getLastRead(), isNull);
  });

  test('ayat harian tetap sepanjang hari dan berganti besok', () {
    (int, int) at(DateTime time) => dailyVerseOf(time, dailyAyahs);

    expect(at(DateTime(2026, 12, 30)), at(DateTime(2026, 12, 30, 23, 59)));
    expect({
      for (var day = 0; day < dailyAyahs.length; day++)
        at(DateTime(2026, 12, 30 + day)),
    }, dailyAyahs.toSet());
  });

  testWidgets('animasi Beranda berhenti sendiri', (tester) async {
    await pumpApp(tester, home: const MainShell());
    expect(tester.binding.hasScheduledFrame, isFalse);

    // Kembali ke Beranda memutarnya lagi, lalu berhenti lagi.
    await openTab(tester, 'Profil');
    await openTab(tester, 'Beranda');
    expect(tester.binding.hasScheduledFrame, isFalse);
  });

  testWidgets('kartu memuat memudar, tidak langsung hilang', (tester) async {
    Widget fade(Widget child) => MaterialApp(home: LoadedFade(child: child));
    await tester.pumpWidget(fade(const Card()));
    await tester.pumpWidget(fade(const Text('isi')));
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.byType(Card), findsOneWidget);
    expect(find.text('isi'), findsOneWidget);

    await tester.pumpAndSettle();
    expect(find.byType(Card), findsNothing);
  });

  testWidgets('tanpa animasi, Beranda langsung lengkap', (tester) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await pumpApp(tester, home: const SizedBox());
    unawaited(
      Navigator.of(tester.element(find.byType(SizedBox).first)).pushReplacement(
        PageRouteBuilder<void>(
          transitionDuration: Duration.zero,
          pageBuilder: (_, _, _) => const MainShell(),
        ),
      ),
    );
    await tester.pump();
    await tester.pump();

    for (final entrance in tester.widgetList<Entrance>(find.byType(Entrance))) {
      expect(entrance.animation.value, 1);
      expect(entrance.animation.isAnimating, isFalse);
    }
    await tester.pumpAndSettle();
  });

  testWidgets('tombol bawah mushaf', (tester) async {
    await pumpApp(tester, home: const MainShell());
    await openFromMore(tester, 'Buka Mushaf');

    // Halaman 1 tidak punya halaman sebelumnya.
    await tester.tap(find.byTooltip('Halaman sebelumnya'));
    await tester.pumpAndSettle();
    expect(find.text('Juz 1 · Halaman 1'), findsOneWidget);

    await tester.tap(find.byTooltip('Halaman berikutnya'));
    await tester.pumpAndSettle();
    expect(find.text('Juz 1 · Halaman 2'), findsOneWidget);

    await tester.tap(find.byTooltip('Baca dengan terjemahan'));
    await tester.pumpAndSettle();
    expect(find.text('Madaniyah · 286 Ayat'), findsOneWidget);
  });

  testWidgets('murottal di mushaf menandai ayat dan membalik halaman', (
    tester,
  ) async {
    await pumpApp(tester, home: const MainShell());
    await openFromHome(tester, 'Mulai Baca dari Awal');
    await tester.tap(find.byTooltip('Halaman berikutnya'));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Putar murottal halaman ini'));
    await tester.pumpAndSettle();
    expect(find.text('Al-Baqarah · Basmalah'), findsOneWidget);
    expect(audio.playing, isTrue);

    audio.finishAyah();
    await tester.pumpAndSettle();
    expect(find.text('Al-Baqarah · Ayat 1'), findsOneWidget);
    MushafPageView view() =>
        tester.widget<MushafPageView>(find.byType(MushafPageView));
    expect(view().selectedVerse, '2:1');

    // Ayat 6 ada di halaman 3.
    for (var ayah = 2; ayah <= 6; ayah++) {
      audio.finishAyah();
      await tester.pumpAndSettle();
    }
    expect(find.text('Juz 1 · Halaman 3'), findsOneWidget);
    expect(view().selectedVerse, '2:6');

    await tester.tap(find.byTooltip('Ayat sebelumnya'));
    await tester.pumpAndSettle();
    expect(find.text('Juz 1 · Halaman 2'), findsOneWidget);

    // Pengguna yang membuka halaman lain tidak ditarik kembali.
    await tester.fling(find.byType(PageView), const Offset(-300, 0), 1000);
    await tester.pumpAndSettle();
    expect(find.text('Juz 1 · Halaman 1'), findsOneWidget);
    audio.finishAyah();
    await tester.pumpAndSettle();
    expect(find.text('Juz 1 · Halaman 1'), findsOneWidget);

    // Setelah mushaf ditutup, murottal masih bisa dihentikan.
    Navigator.of(tester.element(find.byType(PageView))).pop();
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Tutup murottal'));
    await tester.pumpAndSettle();
    expect(audio.playing, isFalse);
    expect(find.byTooltip('Tutup murottal'), findsNothing);
  });

  testWidgets('halaman dengan beberapa surah menawarkan pilihan', (
    tester,
  ) async {
    await pumpApp(tester, home: const QuranReaderScreen(initialPage: 604));
    await tester.tap(find.byTooltip('Putar murottal halaman ini'));
    await tester.pumpAndSettle();
    expect(audio.opened, 0);
    expect(find.text('Putar surah yang mana?'), findsOneWidget);
    for (final name in ['Al-Ikhlas', 'Al-Falaq', 'An-Nas']) {
      expect(find.widgetWithText(ListTile, name), findsOneWidget);
    }

    await tester.tap(find.widgetWithText(ListTile, 'Al-Falaq'));
    await tester.pumpAndSettle();
    expect(find.text('Al-Falaq · Basmalah'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('murottal yang lanjut ke surah berikutnya membalik halaman', (
    tester,
  ) async {
    await pumpApp(tester, home: const QuranReaderScreen(initialPage: 1));
    await tester.tap(find.byTooltip('Putar murottal halaman ini'));
    await tester.pumpAndSettle();
    expect(find.text('Putar surah yang mana?'), findsNothing);
    for (var i = 0; i < 7; i++) {
      audio.finishAyah();
      await tester.pumpAndSettle();
    }
    expect(find.text('Al-Baqarah · Basmalah'), findsOneWidget);
    expect(find.text('Juz 1 · Halaman 2'), findsOneWidget);
  });

  testWidgets('detail surah ikut berganti ke surah berikutnya', (tester) async {
    await pumpApp(tester, home: const MainShell());
    await openTab(tester, 'Al-Qur\'an');
    await tester.tap(find.text('Al-Fatihah'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Putar surah'));
    await tester.pumpAndSettle();
    for (var i = 0; i < 8; i++) {
      audio.finishAyah();
      await tester.pumpAndSettle();
    }
    expect(find.text('Al-Baqarah · Ayat 1'), findsOneWidget);
    expect(find.widgetWithText(AppBar, 'Al-Baqarah'), findsOneWidget);
    expect(find.byTooltip('Putar dari ayat 1').hitTestable(), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('murottal dari ayat yang diketuk di mushaf', (tester) async {
    await pumpApp(tester, home: const MainShell());
    await openFromHome(tester, 'Mulai Baca dari Awal');
    await tester.tap(find.byTooltip('Halaman berikutnya'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('هُدٗى').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Putar dari ayat ini'));
    await tester.pumpAndSettle();

    expect(find.text('Al-Baqarah · Ayat 2'), findsOneWidget);
    expect(audio.current, '002002');
  });

  testWidgets('murottal dari detail surah diikuti gulirannya', (tester) async {
    await pumpApp(tester, home: const MainShell());
    await openTab(tester, 'Al-Qur\'an');
    await tester.tap(find.text('Al-Baqarah'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Putar surah'));
    await tester.pumpAndSettle();
    expect(audio.current, '001001');

    for (var ayah = 1; ayah <= 6; ayah++) {
      audio.finishAyah();
      await tester.pumpAndSettle();
    }
    expect(find.text('Al-Baqarah · Ayat 6'), findsOneWidget);
    expect(find.byTooltip('Putar dari ayat 6').hitTestable(), findsOneWidget);

    await tester.tap(find.byTooltip('Ulangi ayat ini'));
    await tester.pumpAndSettle();
    audio.finishAyah();
    await tester.pumpAndSettle();
    expect(find.text('Al-Baqarah · Ayat 6'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('tafsir dibuka dari menu cepat, bukan dari tab Al-Qur\'an', (
    tester,
  ) async {
    await pumpApp(tester, home: const MainShell());
    // Lima menu sebaris di layar ponsel biasa.
    expect(
      tester.getCenter(find.text('Tafsir')).dy,
      tester.getCenter(find.text('Jadwal Salat')).dy,
    );
    expect(
      tester.getCenter(find.text('Dzikir & Doa')).dy,
      tester.getCenter(find.text('Jadwal Salat')).dy,
    );

    await openFromHome(tester, 'Tafsir');
    expect(find.text('Pilih Kitab Tafsir'), findsOneWidget);

    await openTab(tester, 'Al-Qur\'an');
    expect(find.text('Al-Fatihah'), findsOneWidget);
    expect(find.textContaining('Tafsir'), findsNothing);
  });

  testWidgets('Beranda muat di layar kecil dengan huruf besar', (tester) async {
    await pumpApp(tester, home: const MainShell());
    tester.view.physicalSize = const Size(640, 1136);
    tester.view.devicePixelRatio = 2;
    tester.platformDispatcher.textScaleFactorTestValue = 1.5;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    // Bar murottal juga harus muat di atas menu bawah.
    await openTab(tester, 'Al-Qur\'an');
    final container = ProviderScope.containerOf(
      tester.element(find.byType(MainShell)),
    );
    unawaited(
      container
          .read(quranAudioProvider.notifier)
          .playFrom(container.read(surahListProvider).requireValue[1], 1),
    );
    await tester.pumpAndSettle();
    expect(find.byTooltip('Jeda'), findsOneWidget);

    for (final tab in ['Al-Qur\'an', 'Ibadah', 'Ilmu', 'Profil']) {
      await openTab(tester, tab);
      expect(tester.takeException(), isNull, reason: tab);
    }
  });
}

class _KediriFinder extends PrayerCityFinder {
  @override
  Future<PrayerCity?> find(Coordinates at) async => PrayerCity.fallback;
}
