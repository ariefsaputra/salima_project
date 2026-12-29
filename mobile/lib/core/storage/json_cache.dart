import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';

import '../network/api_config.dart';

final jsonCacheProvider = Provider<JsonCache>((ref) => FileJsonCache());

class CachedJson {
  const CachedJson(this.data, this.savedAt);

  final Map<String, dynamic> data;
  final DateTime savedAt;

  bool isOlderThan(Duration age) =>
      DateTime.now().difference(savedAt).abs() > age;
}

/// Cache respons API di perangkat agar bacaan tetap terbuka saat offline.
abstract class JsonCache {
  Future<CachedJson?> read(String key);

  Future<void> write(String key, Map<String, dynamic> data);
}

/// Satu file per key. Kegagalan penyimpanan tidak pernah menggagalkan layar:
/// aplikasi hanya kembali mengambil data dari server.
class FileJsonCache implements JsonCache {
  FileJsonCache({Future<Directory> Function()? root})
    : _root = root ?? getApplicationSupportDirectory;

  final Future<Directory> Function() _root;

  Future<File> _file(String key) async {
    final root = await _root();
    // Data dari server yang berbeda tidak boleh tercampur.
    final server = base64Url.encode(utf8.encode(ApiConfig.baseUrl));
    return File('${root.path}/api_cache/$server/$key.json');
  }

  @override
  Future<CachedJson?> read(String key) async {
    try {
      final file = await _file(key);
      if (!await file.exists()) return null;

      final json = jsonDecode(await file.readAsString()) as Map;
      return CachedJson(
        json['data'] as Map<String, dynamic>,
        DateTime.parse(json['saved_at'] as String),
      );
    } catch (error) {
      debugPrint('Cache $key tidak terbaca: $error');
      return null;
    }
  }

  @override
  Future<void> write(String key, Map<String, dynamic> data) async {
    try {
      final file = await _file(key);
      await file.parent.create(recursive: true);

      // Ditulis ke file sementara dulu, agar aplikasi yang tertutup di tengah
      // jalan tidak meninggalkan file yang terpotong.
      final temp = File('${file.path}.tmp');
      await temp.writeAsString(
        jsonEncode({
          'saved_at': DateTime.now().toUtc().toIso8601String(),
          'data': data,
        }),
        flush: true,
      );
      await temp.rename(file.path);
    } catch (error) {
      debugPrint('Cache $key gagal disimpan: $error');
    }
  }
}
