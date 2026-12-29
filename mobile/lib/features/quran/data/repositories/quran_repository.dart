import '../../../../core/network/api_client.dart';
import '../../../../core/network/api_exception.dart';
import '../../../../core/storage/json_cache.dart';
import '../models/quran_ayah.dart';
import '../models/quran_page.dart';
import '../models/surah.dart';

class QuranRepository {
  QuranRepository(this._api, this._cache);

  /// Terjemahan Indonesia dari Kementerian Agama.
  static const _translationId = 33;

  /// Jumlah ayat per permintaan, yaitu batas maksimum backend.
  static const ayahsPerChunk = 50;

  static const _surahsMaxAge = Duration(days: 7);
  static const _pagesMaxAge = Duration(days: 30);
  static const _pagesInMemory = 12;

  final ApiClient _api;
  final JsonCache _cache;

  /// Halaman yang baru dipakai, termasuk yang masih diunduh.
  final _recentPages = <int, Future<List<MushafWord>>>{};

  Future<List<Surah>> getSurahs({bool forceRefresh = false}) {
    return _load(
      key: 'chapters',
      path: '/quran/chapters',
      maxAge: forceRefresh ? Duration.zero : _surahsMaxAge,
      parse: (data) => [
        for (final item in data['chapters'] as List)
          Surah.fromJson(item as Map<String, dynamic>),
      ],
    );
  }

  /// Provider mengelompokkan ayat menurut batas halaman cetakan lama, sehingga
  /// sebagian ayat halaman ini bisa terkirim bersama halaman sebelum atau
  /// sesudahnya (misalnya 68:16 di halaman 564). Karena itu halaman tetangga
  /// selalu ikut dibaca, dan kegagalannya tidak boleh diabaikan: halaman bisa
  /// tampil utuh padahal kehilangan ayat.
  Future<MushafPage> getPage(int page, List<Surah> surahs) async {
    final words = await Future.wait([
      for (var number = page - 1; number <= page + 1; number++)
        if (number >= 1 && number <= MushafPage.totalPages) _pageWords(number),
    ]);

    return MushafPage.build(page, words.expand((part) => part), surahs);
  }

  /// Bagian ke-[chunk] (mulai dari 1) dari ayat sebuah surah.
  Future<List<QuranAyah>> getAyahs(int surahNumber, int chunk) {
    return _load(
      key: 'surah_${surahNumber}_${_translationId}_$chunk',
      path: '/quran/verses/by-chapter/$surahNumber',
      query: {
        'translations': '$_translationId',
        'page': chunk,
        'per_page': ayahsPerChunk,
      },
      maxAge: _pagesMaxAge,
      parse: (data) => [
        for (final verse in data['verses'] as List)
          QuranAyah.fromJson(verse as Map<String, dynamic>),
      ],
    );
  }

  Future<List<MushafWord>> _pageWords(int page) {
    // Dihapus lalu disisipkan lagi supaya urutannya menurut pemakaian.
    final words = _recentPages.remove(page) ?? _fetchPageWords(page);
    _recentPages[page] = words;
    words.ignore();
    words.then((value) {
      // Halaman kosong berarti belum tersedia, jadi dicoba lagi nanti.
      if (value.isEmpty) _forget(page, words);
    }, onError: (_) => _forget(page, words));

    if (_recentPages.length > _pagesInMemory) {
      _recentPages.remove(_recentPages.keys.first);
    }

    return words;
  }

  void _forget(int page, Future<List<MushafWord>> words) {
    if (identical(_recentPages[page], words)) _recentPages.remove(page);
  }

  Future<List<MushafWord>> _fetchPageWords(int page) async {
    try {
      return await _load(
        key: 'page_$page',
        path: '/quran/pages/$page',
        maxAge: _pagesMaxAge,
        parse: (data) => [
          for (final verse in data['verses'] as List)
            ...MushafWord.listFromVerse(verse as Map<String, dynamic>),
        ],
      );
    } on ApiException catch (error) {
      if (error.statusCode == 404) return const [];
      rethrow;
    }
  }

  /// Memakai cache yang masih baru, lalu server, lalu cache lama jika server
  /// tidak dapat menjawab. Hasil kosong tidak disimpan, karena PRELIVE belum
  /// memuat seluruh Quran.
  Future<List<T>> _load<T>({
    required String key,
    required String path,
    required Duration maxAge,
    required List<T> Function(Map<String, dynamic> data) parse,
    Map<String, dynamic>? query,
  }) async {
    final cached = await _cache.read(key);
    List<T>? stale;

    if (cached != null) {
      try {
        stale = parse(cached.data);
      } catch (_) {
        // Format lama atau rusak: ambil ulang dari server.
      }
    }
    if (stale != null && !cached!.isOlderThan(maxAge)) return stale;

    try {
      final data = await _api.get(path, queryParameters: query);
      final List<T> items;

      try {
        items = parse(data);
      } catch (_) {
        throw const ApiException('Data Quran dari server tidak sesuai.');
      }

      if (items.isNotEmpty) await _cache.write(key, data);
      return items;
    } on ApiException {
      if (stale != null) return stale;
      rethrow;
    }
  }
}
