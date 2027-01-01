import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:salima/core/network/api_exception.dart';
import 'package:salima/core/storage/json_cache.dart';
import 'package:salima/features/quran/data/models/indonesian_translation.dart';
import 'package:salima/features/quran/data/models/juz.dart';
import 'package:salima/features/quran/data/models/quran_ayah.dart';
import 'package:salima/features/quran/data/models/quran_page.dart';
import 'package:salima/features/quran/data/models/surah.dart';
import 'package:salima/features/quran/data/repositories/quran_repository.dart';

import 'support.dart';

void main() {
  late FakeBackend backend;
  late MemoryCache cache;

  QuranRepository repository() => QuranRepository(backend.client, cache);

  late List<Surah> surahs;

  setUp(() async {
    backend = FakeBackend();
    cache = MemoryCache();
    surahs = await repository().getSurahs();
  });

  String layout(MushafPage page) => page.lines
      .map(
        (line) => switch (line) {
          WordsLine() => 't',
          SurahHeaderLine(:final surah) => 'h${surah.number}',
          BasmalahLine() => 'b',
          MissingLine() => '?',
        },
      )
      .join(' ');

  test('daftar surah memakai nama Arab dan halaman awal', () async {
    expect(surahs, hasLength(114));
    expect(surahs[1].nameArabic, 'البقرة');
    expect(surahs[1].nameLatin, 'Al-Baqarah');
    expect(surahs[1].revelation, 'Madaniyah');
    expect(surahs[1].startPage, 2);
    // Backend baru mengirim nama berbahasa Arab, bukan arti Indonesia.
    expect(surahs[1].translation, isEmpty);
  });

  test('pencarian surah mengabaikan tanda hubung dan spasi', () async {
    final surah = surahs[1];

    expect(surah.matches('al baqarah'), isTrue);
    expect(surah.matches('baqa'), isTrue);
    expect(surah.matches('البقرة'), isTrue);
    expect(surah.matches('2'), isTrue);
    expect(surah.matches('12'), isFalse);
    expect(surah.matches('-'), isFalse);
  });

  test('judul surah dan basmalah mengisi baris yang benar', () async {
    final repo = repository();

    expect(layout(await repo.getPage(1, surahs)), 'h1 t t t t t t t');
    expect(layout(await repo.getPage(2, surahs)), 'h2 b t t t t t t');
    expect(
      layout(await repo.getPage(604, surahs)),
      'h112 b t t h113 b t t t h114 b t t t t',
    );
  });

  test('ayat yang terkirim bersama halaman tetangga tidak hilang', () async {
    final page = await repository().getPage(564, surahs);

    expect(page.words.last.verseKey, '68:16');
    expect(page.isComplete, isTrue);
    expect(page.words.every((word) => word.pageNumber == 564), isTrue);
  });

  test('kegagalan halaman tetangga dilaporkan', () async {
    backend.failing['/quran/pages/565'] = (
      502,
      {'success': false, 'message': 'Gagal mengambil halaman mushaf.'},
    );

    await expectLater(
      repository().getPage(564, surahs),
      throwsA(
        isA<ApiException>().having(
          (error) => error.message,
          'message',
          'Gagal mengambil halaman mushaf.',
        ),
      ),
    );

    backend.failing.clear();
  });

  test('halaman yang belum ada di server kosong dan tidak disimpan', () async {
    final page = await repository().getPage(300, surahs);

    expect(page.isEmpty, isTrue);
    expect(cache.entries.keys, isNot(contains('page_300')));
  });

  test('halaman yang terpotong tidak dianggap lengkap', () async {
    (backend.pages['3'] as List).removeLast();

    expect((await repository().getPage(3, surahs)).isComplete, isFalse);
  });

  test('bacaan yang tersimpan terbuka saat offline', () async {
    await repository().getPage(2, surahs);
    backend.offline = true;

    expect((await repository().getPage(2, surahs)).isComplete, isTrue);
    await expectLater(
      repository().getPage(100, surahs),
      throwsA(isA<ApiException>()),
    );
  });

  test('cache lama dipakai hanya jika server tidak terjangkau', () async {
    await repository().getSurahs();
    cache.entries['chapters'] = CachedJson(
      cache.entries['chapters']!.data,
      DateTime.now().subtract(const Duration(days: 8)),
    );
    backend.requests.clear();

    await repository().getSurahs();
    expect(backend.requests, ['/quran/chapters']);

    backend.offline = true;
    expect(await repository().getSurahs(forceRefresh: true), hasLength(114));
  });

  test('menggeser satu halaman hanya mengunduh satu halaman baru', () async {
    final repo = repository();
    await repo.getPage(2, surahs);
    backend.requests.clear();

    await repo.getPage(3, surahs);

    expect(backend.requests.where((path) => path.contains('pages')), [
      '/quran/pages/4',
    ]);
  });

  test('halaman memakai font miliknya, bukan font tetangganya', () async {
    for (final number in [1, 2, 564, 604]) {
      final page = await repository().getPage(number, surahs);
      expect(page.font!.url, 'https://cdn.test/p$number.ttf');
    }
  });

  test('halaman tersimpan tanpa font diperbarui, tetapi tetap terbuka '
      'saat offline', () async {
    backend.sendsFonts = false;
    await repository().getPage(2, surahs);

    backend.offline = true;
    expect((await repository().getPage(2, surahs)).font, isNull);

    backend
      ..offline = false
      ..sendsFonts = true;
    expect((await repository().getPage(2, surahs)).font, isNotNull);
  });

  test('ayat dan terjemahan tanpa catatan kaki', () async {
    final ayahs = await repository().getAyahs(
      2,
      1,
      IndonesianTranslation.kemenag,
    );

    expect(ayahs[1].text, startsWith('ذَٰلِكَ ٱلۡكِتَٰبُ'));
    expect(
      ayahs[1].translation,
      'Kitab (Alquran) ini tidak ada keraguan padanya; '
      'petunjuk bagi mereka yang bertakwa,',
    );
    expect(ayahs[1].pageNumber, 2);
  });

  test('catatan kaki yang rusak di terjemahan King Fahad', () async {
    final ayahs = await repository().getAyahs(
      1,
      1,
      IndonesianTranslation.kingFahad,
    );

    expect(ayahs[1].translation, 'Segala puji bagi Allah, Tuhan semesta alam.');
    for (final ayah in ayahs) {
      expect(ayah.translation, isNot(matches(r'[<>\d]')), reason: ayah.text);
    }
  });

  test('tiap terjemahan disimpan terpisah di HP', () async {
    final repo = repository();
    final kingFahad = await repo.getAyahs(
      1,
      1,
      IndonesianTranslation.kingFahad,
    );
    final kemenag = await repo.getAyahs(1, 1, IndonesianTranslation.kemenag);
    expect(kemenag[1].translation, isNot(kingFahad[1].translation));

    backend.offline = true;
    final offline = await repo.getAyahs(1, 1, IndonesianTranslation.kingFahad);
    expect(offline[1].translation, kingFahad[1].translation);
  });

  test('awal juz cocok dengan data halaman', () async {
    expect(Juz.all.map((juz) => juz.number), List.generate(30, (i) => i + 1));

    final page = await repository().getPage(Juz.all.first.startPage, surahs);
    expect(page.words.first.verseKey, '1:1');

    // Juz 14, 15, 17, dan seterusnya dimulai tepat di awal surah.
    for (final juz in Juz.all.where((juz) => juz.ayahNumber == 1)) {
      expect(surahs[juz.surahNumber - 1].startPage, juz.startPage);
    }
  });

  test('cache file bertahan dan mengabaikan file rusak', () async {
    final root = await Directory.systemTemp.createTemp('salima');
    addTearDown(() => root.delete(recursive: true));
    final files = FileJsonCache(root: () async => root);

    expect(await files.read('chapters'), isNull);
    await files.write('chapters', {'a': 1});
    expect((await files.read('chapters'))!.data, {'a': 1});

    final file = root
        .listSync(recursive: true)
        .whereType<File>()
        .singleWhere((file) => file.path.endsWith('chapters.json'));
    file.writeAsStringSync('{"saved_at"');
    expect(await files.read('chapters'), isNull);
  });

  test('spasi bekas nomor catatan kaki dibuang, kata tetap utuh', () {
    String shown(String html) => QuranAyah.fromJson({
      'verse_key': '18:1',
      'words': [
        {'text_qpc_hafs': '١', 'v2_page': 293},
      ],
      'translations': [
        {'text': html},
      ],
    }).translation;
    const note = '<sup foot_note=210639>1</sup>';

    expect(
      shown('mengadakan kebengkokan $note di dalamnya;'),
      'mengadakan kebengkokan di dalamnya;',
    );
    expect(shown('kepada mereka $note, "Tahanlah'), 'kepada mereka, "Tahanlah');
    expect(shown('yang amat sulit $note".'), 'yang amat sulit".');
    expect(shown('menjauhkan diri$note dari'), 'menjauhkan diri dari');
    // Spasi pemisah kata tidak boleh hilang.
    expect(shown('dia berkata $note"Ini'), 'dia berkata "Ini');
    expect(shown('ayat $note$note ini'), 'ayat ini');
    // Spasi yang memang ada di sumbernya tidak disentuh.
    expect(shown('di rumahmu.  Dan'), 'di rumahmu.  Dan');
  });
}
