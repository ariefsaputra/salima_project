import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:salima/core/network/api_client.dart';
import 'package:salima/core/storage/json_cache.dart';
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

/// Backend Salima tiruan dengan data asli dari provider.
class FakeBackend implements HttpClientAdapter {
  final chapters = readFixture('chapters');
  final pages = readFixture('pages')! as Map<String, dynamic>;
  final chapterVerses = readFixture('chapter_verses')! as Map<String, dynamic>;
  final requests = <String>[];

  bool offline = false;
  bool sendsFonts = true;
  final failing = <String, (int, Object)>{};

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
