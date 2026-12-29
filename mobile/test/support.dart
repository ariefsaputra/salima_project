import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:salima/core/network/api_client.dart';
import 'package:salima/core/storage/json_cache.dart';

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
  final requests = <String>[];

  bool offline = false;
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
            'data': path == '/quran/chapters'
                ? chapters
                : {'verses': pages[path.split('/').last] ?? []},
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

  @override
  void close({bool force = false}) {}
}
