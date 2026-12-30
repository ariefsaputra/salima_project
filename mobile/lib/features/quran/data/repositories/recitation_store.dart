import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

import '../models/recitation_download.dart';

/// Berkas murottal di penyimpanan pribadi aplikasi.
///
/// Ketentuan Quran Foundation 3.1 b melarang berkasnya dapat dibuka aplikasi
/// lain, jadi jangan dipindahkan ke folder unduhan atau musik HP.
class RecitationStore {
  RecitationStore({Dio? dio, Future<Directory> Function()? root})
    : _dio =
          dio ??
          Dio(
            BaseOptions(
              connectTimeout: const Duration(seconds: 15),
              receiveTimeout: const Duration(seconds: 60),
            ),
          ),
      _root = root ?? getApplicationSupportDirectory;

  static const _manifest = 'unduhan.json';

  final Dio _dio;
  final Future<Directory> Function() _root;

  Future<Directory> _folder() async =>
      Directory('${(await _root()).path}/murottal');

  Future<Directory> _folderOf(DownloadKey key) async => Directory(
    '${(await _folder()).path}/${key.reciterId}/${key.surahNumber}',
  );

  Future<File> _file(DownloadKey key, int ayah) async =>
      File('${(await _folderOf(key)).path}/$ayah.mp3');

  Future<List<RecitationDownload>> readAll() async {
    final folder = await _folder();
    if (!await folder.exists()) return const [];

    final items = <RecitationDownload>[];
    await for (final entry in folder.list(recursive: true)) {
      if (entry is! File || !entry.path.endsWith(_manifest)) continue;
      try {
        final json = jsonDecode(await entry.readAsString());
        items.add(RecitationDownload.fromJson(json as Map<String, dynamic>));
      } catch (error) {
        // Tanpa daftar yang terbaca, berkasnya tidak bisa dipakai lagi.
        debugPrint('Unduhan murottal rusak dihapus: $error');
        await entry.parent.delete(recursive: true);
      }
    }
    return items;
  }

  Future<void> save(RecitationDownload item) async {
    final folder = await _folderOf(item.key);
    await folder.create(recursive: true);
    final temp = File('${folder.path}/$_manifest.tmp');
    await temp.writeAsString(jsonEncode(item.toJson()), flush: true);
    await temp.rename('${folder.path}/$_manifest');
  }

  /// Mengunduh satu ayat dan mengembalikan ukurannya. Berkas lama baru diganti
  /// setelah yang baru utuh.
  Future<int> fetch(
    DownloadKey key,
    int ayah,
    String url, {
    required CancelToken cancelToken,
  }) async {
    final file = await _file(key, ayah);
    final temp = '${file.path}.tmp';
    final response = await _dio.download(url, temp, cancelToken: cancelToken);

    final size = await File(temp).length();
    final type = response.headers.value(Headers.contentTypeHeader) ?? '';
    if (size == 0 || !type.startsWith('audio/')) {
      await File(temp).delete();
      throw FormatException('Bukan berkas audio: $type');
    }

    await File(temp).rename(file.path);
    return size;
  }

  /// Ukuran berkas, atau 0 jika tidak ada.
  Future<int> size(DownloadKey key, int ayah) async {
    final file = await _file(key, ayah);
    return await file.exists() ? file.length() : 0;
  }

  Future<void> deleteAyah(DownloadKey key, int ayah) async {
    final file = await _file(key, ayah);
    if (await file.exists()) await file.delete();
  }

  Future<void> delete(DownloadKey key) async {
    final folder = await _folderOf(key);
    if (await folder.exists()) await folder.delete(recursive: true);
  }

  /// Alamat berkas per ayat untuk pemutar. Null jika ada yang hilang.
  Future<Map<int, String>?> playlist(RecitationDownload item) async {
    final urls = <int, String>{};
    for (final ayah in item.files.keys.toList()..sort()) {
      final file = await _file(item.key, ayah);
      if (!await file.exists()) return null;
      urls[ayah] = file.uri.toString();
    }
    return urls;
  }
}
