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
    expect(find.text('Terjemahan: King Fahad Quran Complex'), findsOneWidget);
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
    expect(find.text('King Fahad Quran Complex'), findsOneWidget);
    await tester.tap(find.text('Terjemahan'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Kementerian Agama RI'));
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('Kementerian Agama RI'), findsOneWidget);

    await open(tester, SurahDetailScreen(surah: fatihah));
    expect(find.text('Terjemahan: Kementerian Agama RI'), findsOneWidget);
    expect(
      find.text('Segala puji bagi Allah, Tuhan seluruh alam,'),
      findsOneWidget,
    );

    expect(await searchedTranslation(tester), 33);
  });
}
