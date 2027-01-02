import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:salima/core/network/api_client.dart';
import 'package:salima/core/storage/json_cache.dart';
import 'package:salima/core/storage/secure_store.dart';
import 'package:salima/core/theme/app_theme.dart';
import 'package:salima/features/quran/data/models/surah.dart';
import 'package:salima/features/quran/presentation/providers/quran_audio_provider.dart';
import 'package:salima/features/quran/presentation/providers/recitation_download_provider.dart';
import 'package:salima/features/quran/presentation/screens/surah_detail_screen.dart';
import 'package:salima/features/quran/presentation/screens/word_screen.dart';
import 'package:salima/features/quran/presentation/screens/verse_search_screen.dart';
import 'package:salima/features/settings/settings_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support.dart';

void main() {
  late FakeBackend backend;

  final fatihah = Surah.fromJson(
    ((readFixture('chapters')! as Map)['chapters'] as List).first
        as Map<String, dynamic>,
  );

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    backend = FakeBackend();
  });

  /// Aplikasi yang baru dibuka, dengan pilihan yang tersimpan di HP.
  Future<void> open(WidgetTester tester, Widget home) async {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 2.75;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        key: UniqueKey(),
        overrides: [
          apiClientProvider.overrideWithValue(backend.client),
          jsonCacheProvider.overrideWithValue(MemoryCache()),
          secureStoreProvider.overrideWithValue(MemorySecureStore()),
          quranAudioEngineProvider.overrideWithValue(FakeAudioEngine()),
          recitationStoreProvider.overrideWithValue(MemoryRecitationStore()),
        ],
        child: MaterialApp(theme: AppTheme.light, home: home),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<Object?> searchedTranslation(WidgetTester tester) async {
    await open(tester, const VerseSearchScreen());
    await tester.enterText(find.byType(TextField), 'puji');
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    return backend.searches.last['translation'];
  }

  testWidgets('King Fahad menjadi bawaan di bacaan dan pencarian', (
    tester,
  ) async {
    await open(tester, SurahDetailScreen(surah: fatihah));
    expect(
      find.text('Segala puji bagi Allah, Tuhan semesta alam.'),
      findsOneWidget,
    );

    expect(await searchedTranslation(tester), 134);
  });

  testWidgets('pilihan Kemenag diingat dan dipakai di mana-mana', (
    tester,
  ) async {
    await open(tester, const SettingsScreen());
    expect(find.text('King Fahad Quran Complex · Per ayat'), findsOneWidget);
    await tester.tap(find.text('Terjemahan'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Kementerian Agama RI'));
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('Kementerian Agama RI · Per ayat'), findsOneWidget);

    await open(tester, SurahDetailScreen(surah: fatihah));
    expect(
      find.text('Segala puji bagi Allah, Tuhan seluruh alam,'),
      findsOneWidget,
    );

    expect(await searchedTranslation(tester), 33);
  });

  const verseTranslation = 'Segala puji bagi Allah, Tuhan semesta alam.';

  void sendMeanings() => backend.wordMeanings.addAll({
    '1:1': ['dengan nama', 'Allah', 'Maha Pengasih', 'Maha Penyayang'],
    '1:2': ['segala puji', 'bagi Allah', null, 'seluruh alam'],
    // Kurang satu kata.
    '1:3': ['Maha Pengasih'],
  });

  Future<void> choosePerWord(WidgetTester tester) async {
    await open(tester, const SettingsScreen());
    await tester.tap(find.text('Terjemahan'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Per kata'));
    await tester.pumpAndSettle();
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('King Fahad Quran Complex · Per kata'), findsOneWidget);
  }

  testWidgets('pilihan per kata diingat dan mengubah bacaan surah', (
    tester,
  ) async {
    sendMeanings();
    await choosePerWord(tester);
    await open(tester, SurahDetailScreen(surah: fatihah));

    expect(find.text('بِسۡمِ'), findsOneWidget);
    expect(find.text('dengan nama'), findsOneWidget);
    // Terjemahan ayat tetap di bawahnya, seperti pada tampilan per ayat.
    expect(find.textContaining('Dengan menyebut'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.tap(find.text('dengan nama'));
    await tester.pumpAndSettle();
    final screen = tester.widget<WordScreen>(find.byType(WordScreen));
    expect((screen.verse, screen.position), ((1, 1), 1));
  });

  testWidgets('ayat dengan arti yang disembunyikan memuat terjemahannya', (
    tester,
  ) async {
    sendMeanings();
    await choosePerWord(tester);
    await open(tester, SurahDetailScreen(surah: fatihah));

    expect(find.text('segala puji'), findsOneWidget);
    expect(find.text('*'), findsOneWidget);
    expect(find.textContaining('* Arti kata ini tidak'), findsOneWidget);
    expect(find.text(verseTranslation), findsOneWidget);
  });

  testWidgets('arti yang jumlahnya tidak cocok tidak dipasangkan', (
    tester,
  ) async {
    sendMeanings();
    await choosePerWord(tester);
    await open(tester, SurahDetailScreen(surah: fatihah));

    // Teks Arab 1:3 tetap satu baris utuh dengan terjemahan ayatnya.
    final verse = ((backend.chapterVerses['1'] as List)[2] as Map);
    final words = (verse['words'] as List).cast<Map<String, dynamic>>();
    final text = words.map((word) => word['text_qpc_hafs']).join(' ');
    await tester.scrollUntilVisible(
      find.text(text),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text(text), findsOneWidget);
  });

  testWidgets('server tanpa arti per kata kembali ke terjemahan ayat', (
    tester,
  ) async {
    const path = '/quran/verses/by-chapter/1/words';
    sendMeanings();
    backend.failing[path] = (404, {'success': false});
    await choosePerWord(tester);
    await open(tester, SurahDetailScreen(surah: fatihah));

    expect(find.textContaining('Arti per kata belum dapat dimuat'), findsOne);
    expect(find.text(verseTranslation), findsOneWidget);

    backend.failing.remove(path);
    await tester.tap(find.text('Muat arti per kata'));
    await tester.pumpAndSettle();
    expect(find.text('dengan nama'), findsOneWidget);
  });
}
