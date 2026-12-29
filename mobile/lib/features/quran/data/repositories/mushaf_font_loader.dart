import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';

/// Memuat font QCF V2, yang berbeda untuk setiap halaman mushaf.
///
/// Font diunduh sekali per halaman (paling besar 0,9 MB) lalu disimpan di
/// perangkat. Seluruh 604 font berukuran sekitar 196 MB, jadi tidak pernah
/// diunduh sekaligus.
class MushafFontLoader {
  MushafFontLoader({Dio? dio, Future<Directory> Function()? root})
    : _dio =
          dio ??
          Dio(
            BaseOptions(
              connectTimeout: const Duration(seconds: 15),
              receiveTimeout: const Duration(seconds: 60),
            ),
          ),
      _root = root ?? getApplicationSupportDirectory;

  final Dio _dio;
  final Future<Directory> Function() _root;
  final _families = <int, Future<String?>>{};

  /// Nama keluarga font halaman [page], atau null jika belum bisa dipakai.
  Future<String?> load(int page, String? url) {
    // Font halaman 1 disertakan di aplikasi.
    if (page == 1) return Future.value('QcfPage1');
    if (url == null) return Future.value();

    return _families[page] ??= _load(page, url).then((family) {
      // Dicoba lagi saat halamannya dibuka berikutnya.
      if (family == null) _families.remove(page);
      return family;
    });
  }

  Future<String?> _load(int page, String url) async {
    try {
      final file = await _file(page);
      var bytes = await _read(file);

      if (bytes == null || !isUsableFont(bytes)) {
        final response = await _dio.get<List<int>>(
          url,
          options: Options(responseType: ResponseType.bytes),
        );
        bytes = Uint8List.fromList(response.data!);
        if (!isUsableFont(bytes)) {
          throw const FormatException('Bukan berkas font yang utuh.');
        }
        await _write(file, bytes);
      }

      final family = 'QcfPage$page';
      final loader = FontLoader(family)
        ..addFont(Future.value(ByteData.sublistView(bytes)));
      await loader.load();
      return family;
    } catch (error) {
      debugPrint('Font halaman $page belum dapat dipakai: $error');
      return null;
    }
  }

  /// Font yang rusak membuat sistem menggambar glyph dari font lain, yang
  /// berarti kata Quran yang salah. Karena itu keutuhannya diperiksa dulu.
  @visibleForTesting
  static bool isUsableFont(Uint8List bytes) {
    if (bytes.length < 12) return false;
    final data = ByteData.sublistView(bytes);
    if (data.getUint32(0) != 0x00010000) return false;

    final tables = data.getUint16(4);
    if (tables == 0 || bytes.length < 12 + tables * 16) return false;

    for (var i = 0; i < tables; i++) {
      final record = 12 + i * 16;
      final end = data.getUint32(record + 8) + data.getUint32(record + 12);
      if (end > bytes.length) return false;
    }
    return true;
  }

  Future<File?> _file(int page) async {
    try {
      return File('${(await _root()).path}/mushaf_fonts/qcf_v2/p$page.ttf');
    } catch (_) {
      return null;
    }
  }

  Future<Uint8List?> _read(File? file) async {
    try {
      return file != null && await file.exists()
          ? await file.readAsBytes()
          : null;
    } catch (_) {
      return null;
    }
  }

  Future<void> _write(File? file, Uint8List bytes) async {
    if (file == null) return;
    try {
      await file.parent.create(recursive: true);
      final temp = File('${file.path}.tmp');
      await temp.writeAsBytes(bytes, flush: true);
      await temp.rename(file.path);
    } catch (error) {
      debugPrint('Font gagal disimpan: $error');
    }
  }
}
