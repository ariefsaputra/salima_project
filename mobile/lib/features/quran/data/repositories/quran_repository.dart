import '../../../../core/network/api_client.dart';
import '../../../../core/network/api_exception.dart';
import '../../../../core/storage/json_cache.dart';
import '../models/indonesian_translation.dart';
import '../models/quran_ayah.dart';
import '../models/quran_page.dart';
import '../models/reciter.dart';
import '../models/related_words.dart';
import '../models/surah.dart';
import '../models/surah_recitation.dart';
import '../models/tafsir.dart';
import '../models/verse_search.dart';
import '../models/word_detail.dart';
import '../models/word_meaning.dart';

class QuranRepository {
  QuranRepository(this._api, this._cache);

  /// Jumlah ayat per permintaan, yaitu batas maksimum backend.
  static const ayahsPerChunk = 50;

  static const _recitationsMaxAge = Duration(days: 7);
  static const _surahsMaxAge = Duration(days: 7);
  static const _pagesMaxAge = Duration(days: 30);
  static const _tafsirMaxAge = Duration(days: 30);
  static const _pagesInMemory = 12;

  final ApiClient _api;
  final JsonCache _cache;

  /// Halaman yang baru dipakai, termasuk yang masih diunduh.
  final _recentPages = <int, Future<MushafPageData>>{};

  Future<List<Surah>> getSurahs({bool forceRefresh = false}) {
    return _load(
      key: 'chapters',
      path: '/quran/chapters',
      maxAge: forceRefresh ? Duration.zero : _surahsMaxAge,
      parse: (json) => [
        for (final item in _data(json)['chapters'] as List)
          Surah.fromJson(item as Map<String, dynamic>),
      ],
      isEmpty: (items) => items.isEmpty,
    );
  }

  /// Provider mengelompokkan ayat menurut batas halaman cetakan lama, sehingga
  /// sebagian ayat halaman ini bisa terkirim bersama halaman sebelum atau
  /// sesudahnya (misalnya 68:16 di halaman 564). Karena itu halaman tetangga
  /// selalu ikut dibaca, dan kegagalannya tidak boleh diabaikan: halaman bisa
  /// tampil utuh padahal kehilangan ayat.
  Future<MushafPage> getPage(int page, List<Surah> surahs) async {
    final parts = await Future.wait([
      for (var number = page - 1; number <= page + 1; number++)
        if (number >= 1 && number <= MushafPage.totalPages) _pageData(number),
    ]);

    return MushafPage.build(
      page,
      parts.expand((part) => part.words),
      surahs,
      // Glyph halaman ini hanya cocok dengan font halaman ini.
      font: parts[page == 1 ? 0 : 1].font,
    );
  }

  /// Bagian ke-[chunk] (mulai dari 1) dari ayat sebuah surah.
  Future<List<QuranAyah>> getAyahs(
    int surahNumber,
    int chunk,
    IndonesianTranslation translation,
  ) {
    return _load(
      key: 'surah_${surahNumber}_${translation.id}_$chunk',
      path: '/quran/verses/by-chapter/$surahNumber',
      query: {
        'translations': '${translation.id}',
        'page': chunk,
        'per_page': ayahsPerChunk,
      },
      maxAge: _pagesMaxAge,
      parse: (json) => [
        for (final verse in _data(json)['verses'] as List)
          QuranAyah.fromJson(verse as Map<String, dynamic>),
      ],
      isEmpty: (items) => items.isEmpty,
    );
  }

  /// Audio per ayat untuk satu surah, berurutan.
  Future<SurahRecitation> getRecitation(int reciterId, int surahNumber) {
    return _load(
      key: 'recitation_${reciterId}_$surahNumber',
      path: '/quran/recitations/$reciterId/chapters/$surahNumber/verses',
      maxAge: _recitationsMaxAge,
      parse: (json) => SurahRecitation.fromJson(_data(json)),
      isEmpty: (recitation) => recitation.ayahs.isEmpty,
    );
  }

  /// Qari untuk audio per ayat, menurut abjad.
  Future<List<Reciter>> getReciters() {
    return _load(
      key: 'reciters',
      path: '/quran/resources/recitations',
      maxAge: _recitationsMaxAge,
      parse: (json) => [
        for (final item in _data(json)['recitations'] as List)
          Reciter.fromCatalog(item as Map<String, dynamic>),
      ]..sort((a, b) => a.label.compareTo(b.label)),
      isEmpty: (items) => items.isEmpty,
    );
  }

  /// Berkas satu surah yang boleh disimpan di HP. Tidak memakai cache, karena
  /// daftar kosong berarti unduhannya harus dihapus.
  Future<List<AyahAudio>> getDownloadableAudio(
    int reciterId,
    int surahNumber,
  ) async {
    final json = await _api.get(
      '/quran/recitations/$reciterId/chapters/$surahNumber/downloads',
    );

    try {
      return SurahRecitation.ayahsFromJson(_data(json)['verses']);
    } catch (_) {
      throw const ApiException('Daftar unduhan dari server tidak sesuai.');
    }
  }

  /// Kitab tafsir yang ditawarkan backend, sesuai urutan tampil.
  Future<List<TafsirKitab>> getTafsirKitabs() {
    return _load(
      key: 'tafsirs',
      path: '/quran/tafsirs',
      maxAge: _surahsMaxAge,
      parse: (json) => [
        for (final item in _data(json)['tafsirs'] as List)
          TafsirKitab.fromJson(item as Map<String, dynamic>),
      ],
      isEmpty: (items) => items.isEmpty,
    );
  }

  /// Null jika kitab ini tidak memuat tafsir ayat tersebut.
  Future<Tafsir?> getTafsir(String kitabId, int surah, int ayah) async {
    try {
      return await _load<Tafsir>(
        key: 'tafsir_${kitabId}_${surah}_$ayah',
        path: '/quran/tafsirs/$kitabId/verses/$surah:$ayah',
        maxAge: _tafsirMaxAge,
        parse: (json) => Tafsir.fromJson(_data(json)),
        isEmpty: (tafsir) => tafsir.blocks.isEmpty,
      );
    } on ApiException catch (error) {
      if (error.statusCode == 404) return null;
      rethrow;
    }
  }

  /// Kata-kata satu ayat. Kosong jika server belum menyediakannya.
  Future<List<WordDetail>> getVerseWords(int surah, int ayah) async {
    try {
      return await _load(
        key: 'words_${surah}_$ayah',
        path: '/quran/verses/$surah:$ayah/words',
        maxAge: _pagesMaxAge,
        parse: (json) => [
          for (final word in _data(json)['words'] as List)
            WordDetail.fromJson(word as Map<String, dynamic>),
        ],
        isEmpty: (words) => words.isEmpty,
        // Tersimpan sebelum susunan kata dimasukkan ke server.
        isOutdated: (words) => words.every((word) => word.segments.isEmpty),
      );
    } on ApiException catch (error) {
      if (error.statusCode == 404) return const [];
      rethrow;
    }
  }

  /// Kata di seluruh Al-Qur'an yang seakar atau sebentuk dengan satu kata.
  Future<RelatedWords> getRelatedWords(
    (int, int) verse,
    int position,
    WordMatch match,
    int page,
  ) {
    final (surah, ayah) = verse;

    return _load(
      key: 'related_words_${surah}_${ayah}_${position}_${match.name}_$page',
      path: '/quran/verses/$surah:$ayah/words/$position/related',
      query: {
        'match': match.name,
        'page': page,
        'per_page': RelatedWords.perPage,
      },
      // Sama seperti arti per kata: arti yang kemudian disembunyikan server
      // tidak boleh lama bertahan di HP.
      maxAge: _surahsMaxAge,
      parse: (json) => RelatedWords.fromJson(_data(json)),
      isEmpty: (related) => related.words.isEmpty,
      // Tersimpan sebelum teks kata disinkronkan di server.
      isOutdated: (related) => related.words.any((word) => word.text == null),
    );
  }

  /// Arti setiap kata per nomor ayat, untuk bagian yang sama dengan [getAyahs].
  Future<Map<int, List<WordMeaning>>> getWordMeanings(int surah, int chunk) {
    return _load(
      key: 'word_meanings_${surah}_$chunk',
      path: '/quran/verses/by-chapter/$surah/words',
      query: {'page': chunk, 'per_page': ayahsPerChunk},
      // Lebih singkat dari teks ayat, supaya arti yang kemudian disembunyikan
      // server tidak lama bertahan di HP.
      maxAge: _surahsMaxAge,
      parse: (json) => {
        for (final verse in _data(json)['verses'] as List)
          int.parse(((verse as Map)['verse_key'] as String).split(':').last): [
            for (final word in verse['words'] as List)
              (
                text: (word as Map)['meaning'] as String?,
                isHidden: word['is_meaning_hidden'] as bool,
              ),
          ],
      },
      isEmpty: (verses) => verses.isEmpty,
    );
  }

  /// Mencari ayat lewat server. Tidak disimpan di HP, karena hasil lama bisa
  /// menyesatkan setelah isi indeks di server bertambah.
  Future<VerseSearchResult> searchVerses(VerseSearchRequest request) async {
    final json = await _api.get(
      '/quran/search',
      queryParameters: {
        'q': request.query,
        'translation': request.translationId,
        'chapter': ?request.surahNumber,
        'page': request.page,
        'per_page': VerseSearchResult.perPage,
      },
    );

    try {
      return VerseSearchResult.fromJson(_data(json));
    } catch (_) {
      throw const ApiException('Hasil pencarian dari server tidak sesuai.');
    }
  }

  Future<MushafPageData> _pageData(int page) {
    // Dihapus lalu disisipkan lagi supaya urutannya menurut pemakaian.
    final words = _recentPages.remove(page) ?? _fetchPageData(page);
    _recentPages[page] = words;
    words.ignore();
    words.then((value) {
      // Halaman kosong berarti belum tersedia, jadi dicoba lagi nanti.
      if (value.words.isEmpty) _forget(page, words);
    }, onError: (_) => _forget(page, words));

    if (_recentPages.length > _pagesInMemory) {
      _recentPages.remove(_recentPages.keys.first);
    }

    return words;
  }

  void _forget(int page, Future<MushafPageData> words) {
    if (identical(_recentPages[page], words)) _recentPages.remove(page);
  }

  Future<MushafPageData> _fetchPageData(int page) async {
    try {
      return await _load(
        key: 'page_$page',
        path: '/quran/pages/$page',
        maxAge: _pagesMaxAge,
        parse: (json) => MushafPageData([
          for (final verse in _data(json)['verses'] as List)
            ...MushafWord.listFromVerse(verse as Map<String, dynamic>),
        ], font: MushafFontSource.fromJson((json['mushaf'] as Map?)?['font'])),
        isEmpty: (page) => page.words.isEmpty,
        // Tersimpan sebelum backend mengirim font mushaf.
        isOutdated: (page) => page.font == null,
      );
    } on ApiException catch (error) {
      if (error.statusCode == 404) return const MushafPageData([]);
      rethrow;
    }
  }

  static Map<String, dynamic> _data(Map<String, dynamic> json) =>
      json['data'] as Map<String, dynamic>;

  /// Memakai cache yang masih baru, lalu server, lalu cache lama jika server
  /// tidak dapat menjawab. Hasil kosong tidak disimpan, karena PRELIVE belum
  /// memuat seluruh Quran.
  Future<T> _load<T>({
    required String key,
    required String path,
    required Duration maxAge,
    required T Function(Map<String, dynamic> json) parse,
    required bool Function(T value) isEmpty,
    bool Function(T value)? isOutdated,
    Map<String, dynamic>? query,
  }) async {
    final cached = await _cache.read(key);
    T? stale;

    if (cached != null) {
      try {
        stale = parse(cached.data);
      } catch (_) {
        // Format lama atau rusak: ambil ulang dari server.
      }
    }
    if (stale != null &&
        !cached!.isOlderThan(maxAge) &&
        !(isOutdated?.call(stale) ?? false)) {
      return stale;
    }

    try {
      final json = await _api.get(path, queryParameters: query);
      final T value;

      try {
        value = parse(json);
      } catch (_) {
        throw const ApiException('Data Quran dari server tidak sesuai.');
      }

      if (!isEmpty(value)) await _cache.write(key, json);
      return value;
    } on ApiException {
      if (stale != null) return stale;
      rethrow;
    }
  }
}
