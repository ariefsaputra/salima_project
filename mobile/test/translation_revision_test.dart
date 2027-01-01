import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:salima/features/quran/data/models/indonesian_translation.dart';
import 'package:salima/features/quran/data/models/quran_ayah.dart';
import 'package:salima/features/quran/data/models/translation_revision.dart';
import 'package:salima/features/quran/data/models/verse_search.dart';
import 'package:salima/features/quran/data/repositories/quran_repository.dart';
import 'package:salima/features/quran/data/repositories/translation_voice.dart';
import 'package:salima/features/quran/presentation/widgets/ayah_with_translation.dart';

import 'support.dart';

/// Bentuk jawaban `TranslationRevisions` di backend.
Map<String, dynamic> translation({Map<String, dynamic>? revision}) => {
  'resource_id': 134,
  'text': 'karena mencari keridaan Tuhan-nya',
  'revision': ?revision,
};

const replacement = {
  'text': 'karena mencari Wajah Rabbnya',
  'adapted': true,
  'source': {
    'name': 'Tafsir As-Sa\'di berbahasa Indonesia',
    'publisher': 'QuranEnc.com',
    'url': 'https://quranenc.com/id/browse/indonesian_saadi',
    'version': '1.0.0',
  },
  'note': null,
};
const note = {
  'text': null,
  'adapted': false,
  'source': null,
  'note': 'Catatan Salima: lafaz Arabnya "wajhahu", artinya "wajah-Nya".',
};
const credit =
    'Terjemahan ayat ini: Tafsir As-Sa\'di berbahasa Indonesia, QuranEnc.com '
    'versi 1.0.0, disesuaikan Salima.';

Map<String, dynamic> verse(Map<String, dynamic>? revision) => {
  'verse_key': '13:22',
  'words': [
    {'v2_page': 252, 'text_qpc_hafs': 'وَٱلَّذِينَ'},
  ],
  'translations': [translation(revision: revision)],
};

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('teks pengganti tampil bersama sumbernya', (tester) async {
    Future<void> show(Map<String, dynamic>? revision) => tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: AyahWithTranslation(ayah: QuranAyah.fromJson(verse(revision))),
        ),
      ),
    );

    await show(replacement);
    expect(find.text('karena mencari Wajah Rabbnya'), findsOneWidget);
    expect(find.text(credit), findsOneWidget);
    expect(find.textContaining('keridaan'), findsNothing);

    await show(note);
    expect(find.text('karena mencari keridaan Tuhan-nya'), findsOneWidget);
    expect(find.textContaining('Catatan Salima'), findsOneWidget);

    await show(null);
    expect(find.text('karena mencari keridaan Tuhan-nya'), findsOneWidget);
    expect(find.textContaining('Salima'), findsNothing);
  });

  test('hasil pencarian memakai teks pengganti', () {
    final found = FoundVerse.fromJson({
      'chapter_id': 13,
      'verse_number': 22,
      'page_number': 252,
      'text_qpc_hafs': 'وَٱلَّذِينَ',
      'translation': translation(revision: replacement),
    });
    expect(found.translation, 'karena mencari Wajah Rabbnya');
    expect(found.remark, credit);
  });

  test('ayat yang tersimpan tanpa pengganti diambil ulang', () async {
    final backend = FakeBackend();
    final cache = MemoryCache();
    final repository = QuranRepository(backend.client, cache);

    Future<String> read(IndonesianTranslation translation) async =>
        (await repository.getAyahs(13, 1, translation)).single.translation;

    for (final translation in IndonesianTranslation.values) {
      await cache.write('surah_13_${translation.id}_1', {
        'data': {
          'verses': [verse(null)],
        },
      });
    }
    backend.chapterVerses['13'] = [verse(replacement)];
    backend.kingFahad['13:22'] = 'dari server';

    expect(await read(IndonesianTranslation.kingFahad), 'dari server');
    expect(
      await read(IndonesianTranslation.kemenag),
      'karena mencari keridaan Tuhan-nya',
    );
  });

  test('setiap ayat pengganti punya suara di dalam aplikasi', () async {
    final folder = await Directory.systemTemp.createTemp();
    addTearDown(() => folder.delete(recursive: true));
    final voice = TranslationVoice(root: () async => folder);

    for (final key in TranslationRevision.replaced.keys) {
      final [surah, ayah] = key.split(':').map(int.parse).toList();
      final file = File.fromUri(Uri.parse(await voice.fetch(surah, ayah)));
      expect(
        file.readAsBytesSync(),
        File('assets/audio/terjemahan/${surah}_$ayah.ogg').readAsBytesSync(),
      );
    }
    expect(
      Directory('assets/audio/terjemahan').listSync(),
      hasLength(TranslationRevision.replaced.length),
    );
    expect(TranslationVoice.labelOf(13, 22), 'Tafsir As-Sa\'di');
    expect(TranslationVoice.labelOf(13, 21), 'King Fahad Quran Complex');
  });

  test('daftar ayat sama dengan di server', () {
    final config = File(
      '../web/config/quran_translation.php',
    ).readAsStringSync();
    final keys = RegExp(
      r"^        '(\d+:\d+)' =>",
      multiLine: true,
    ).allMatches(config).map((match) => match[1]);
    expect(keys, unorderedEquals(TranslationRevision.verses));
  });
}
