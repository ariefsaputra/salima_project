import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:salima/core/network/api_client.dart';
import 'package:salima/core/storage/json_cache.dart';
import 'package:salima/core/storage/secure_store.dart';
import 'package:salima/features/prayer/data/repositories/device_location.dart';
import 'package:salima/features/prayer/data/repositories/prayer_city_finder.dart';
import 'package:salima/features/quran/data/repositories/mushaf_font_loader.dart';

Object? readFixture(String name) =>
    jsonDecode(File('test/fixtures/$name.json').readAsStringSync());

class MemoryCache implements JsonCache {
  final entries = <String, CachedJson>{};

  @override
  Future<CachedJson?> read(String key) async => entries[key];

  @override
  Future<void> write(String key, Map<String, dynamic> data) async =>
      entries[key] = CachedJson(data, DateTime.now());
}

class MemorySecureStore implements SecureStore {
  final values = <String, String>{};

  @override
  Future<String?> read(String key) async => values[key];

  @override
  Future<void> write(String key, String value) async => values[key] = value;

  @override
  Future<void> delete(String key) async => values.remove(key);
}

/// Backend Salima tiruan dengan data asli dari provider.
class FakeBackend implements HttpClientAdapter {
  final chapters = readFixture('chapters');
  final pages = readFixture('pages')! as Map<String, dynamic>;
  final chapterVerses = readFixture('chapter_verses')! as Map<String, dynamic>;
  final requests = <String>[];

  bool offline = false;
  bool sendsFonts = true;
  final failing = <String, (int, Object)>{};

  /// Bookmark per token, termasuk yang sudah dihapus.
  final accounts = <String, Map<String, Map<String, dynamic>>>{};
  int _accountsCreated = 0;

  /// Posisi baca per token.
  final lastReads = <String, Map<String, dynamic>>{};

  /// Jam server. Waktu dari HP yang lebih maju dibatasi ke sini.
  String serverTime = '2100-01-01T00:00:00.000Z';

  /// Dipanggil setelah data pengguna diterima, sebelum dijawab.
  Future<void> Function()? beforeSyncReply;

  Set<String> bookmarksOf(String token) => {
    for (final MapEntry(:key, :value) in accounts[token]!.entries)
      if (value['deleted'] != true) key,
  };

  late final client = ApiClient(
    dio: Dio(BaseOptions(baseUrl: 'http://salima.test/api/v1'))
      ..httpClientAdapter = this,
  );

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<List<int>>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    if (offline) {
      throw DioException.connectionError(
        requestOptions: options,
        reason: 'offline',
      );
    }

    final path = options.path;
    requests.add(path);

    final (status, body) =
        failing[path] ??
        await _accountReply(options) ??
        (
          200,
          {
            'success': true,
            'data': _data(options),
            if (sendsFonts && path.startsWith('/quran/pages/'))
              'mushaf': {
                'font': {
                  'format': 'ttf',
                  'url': 'https://cdn.test/p${path.split('/').last}.ttf',
                  'attribution': 'Quran fonts provided by Quran Foundation.',
                },
              },
          },
        );

    return ResponseBody.fromString(
      jsonEncode(body),
      status,
      headers: {
        'content-type': ['application/json'],
      },
    );
  }

  Future<(int, Object)?> _accountReply(RequestOptions options) async {
    if (options.path == '/auth/guest') {
      final token = 'token-${++_accountsCreated}';
      accounts[token] = {};
      return (
        201,
        {
          'success': true,
          'data': {'token': token},
        },
      );
    }
    if (!options.path.startsWith('/me/')) return null;

    final header = options.headers['Authorization'] as String? ?? '';
    final token = header.replaceFirst('Bearer ', '');
    final bookmarks = accounts[token];
    if (bookmarks == null) {
      return (
        401,
        {'success': false, 'message': 'Token tidak ada atau tidak berlaku.'},
      );
    }

    if (options.path == '/me/quran/last-read') {
      if (options.method == 'PUT') _saveLastRead(token, options.data as Map);
      final reply = lastReads[token];
      await beforeSyncReply?.call();
      return (200, {'success': true, 'data': reply});
    }

    final changes = (options.data as Map)['changes'] as List;
    if (changes.length > 500) return (422, {'success': false});

    for (final change in changes.cast<Map<String, dynamic>>()) {
      final key = change['verse_key'] as String;
      final time = change['updated_at'] as String;
      final known = bookmarks[key]?['updated_at'] as String?;
      // Yang terbaru menang, seperti di backend.
      if (known == null || time.compareTo(known) >= 0) bookmarks[key] = change;
    }

    final reply = [
      for (final MapEntry(:key, :value) in bookmarks.entries)
        if (value['deleted'] != true)
          {'verse_key': key, 'updated_at': value['updated_at']},
    ];
    await beforeSyncReply?.call();
    return (200, {'success': true, 'data': reply});
  }

  void _saveLastRead(String token, Map<dynamic, dynamic> change) {
    var time = change['updated_at'] as String;
    if (time.compareTo(serverTime) > 0) time = serverTime;
    final known = lastReads[token]?['updated_at'] as String?;
    if (known != null && time.compareTo(known) < 0) return;

    final key = change['verse_key'] as String;
    final [chapter, verse] = key.split(':').map(int.parse).toList();
    lastReads[token] = {
      'verse_key': key,
      'chapter_id': chapter,
      'verse_number': verse,
      'page_number': change['page_number'],
      'updated_at': time,
    };
  }

  Object? _data(RequestOptions options) {
    final id = options.path.split('/').last;

    if (options.path == '/quran/chapters') return chapters;
    if (options.path.startsWith('/quran/pages/')) {
      return {'verses': pages[id] ?? []};
    }

    // /quran/verses/by-chapter/{id}, dengan paginasi seperti backend.
    final verses = chapterVerses[id] as List? ?? [];
    final perPage = options.queryParameters['per_page'] as int;
    final page = options.queryParameters['page'] as int;
    return {'verses': verses.skip((page - 1) * perPage).take(perPage).toList()};
  }

  @override
  void close({bool force = false}) {}
}

/// Tanpa unduhan: hanya font halaman 1 yang ada, sisanya memakai cadangan.
class BundledFontsOnly extends MushafFontLoader {
  final requested = <int, String?>{};

  @override
  Future<String?> load(int page, String? url) {
    requested[page] = url;
    return super.load(page, null);
  }
}

/// Lokasi HP tiruan. Bawaannya izin ditolak.
class FakeDeviceLocation extends DeviceLocation {
  Coordinates? at;
  LocationIssue? issue;
  final asked = <bool>[];
  int settingsOpened = 0;

  @override
  Future<Coordinates> current({required bool ask}) async {
    asked.add(ask);
    final at = this.at;
    if (issue != null || at == null) {
      throw LocationException(issue ?? LocationIssue.denied);
    }
    return at;
  }

  @override
  Future<void> openAppSettings() async => settingsOpened++;

  @override
  Future<void> openLocationSettings() async => settingsOpened++;
}
