import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';

import '../../../../core/network/api_exception.dart';
import '../models/indonesian_translation.dart';
import '../models/translation_revision.dart';

/// Audio terjemahan per ayat, buatan `tools/audio_terjemahan`.
///
/// Setiap surah adalah satu berkas berisi audio semua ayatnya, dan yang diminta
/// hanya bagian untuk satu ayat. Letak bagiannya ada di [_index], jadi keduanya
/// harus berasal dari rilis yang sama.
class TranslationVoice {
  TranslationVoice({
    Dio? dio,
    Future<Directory> Function()? root,
    Future<String> Function()? index,
    AssetBundle? assets,
  }) : _dio =
           dio ??
           Dio(
             BaseOptions(
               connectTimeout: const Duration(seconds: 15),
               receiveTimeout: const Duration(seconds: 30),
             ),
           ),
       _root = root ?? getTemporaryDirectory,
       _assets = assets ?? rootBundle,
       _loadIndex = index ?? (() => rootBundle.loadString(_index));

  /// Terjemahan yang dibacakan, apa pun pilihan teks di layar.
  static const translation = IndonesianTranslation.kingFahad;

  /// Nama terjemahan yang dibacakan untuk satu ayat.
  static String labelOf(int surah, int ayah) =>
      TranslationRevision.replaced['$surah:$ayah'] ?? translation.label;

  static const baseUrl =
      'https://github.com/ariefsaputra/salima_project/releases/download/'
      'audio-terjemahan-m3-v1';
  static const _index = 'assets/data/translation_audio.json';

  final Dio _dio;
  final Future<Directory> Function() _root;
  final Future<String> Function() _loadIndex;
  final AssetBundle _assets;

  /// Ukuran audio setiap ayat dalam byte, per nomor surah.
  Future<Map<String, dynamic>>? _sizes;

  Future<Directory> _folder() async =>
      Directory('${(await _root()).path}/terjemahan');

  /// Alamat berkas suara untuk terjemahan satu ayat.
  Future<String> fetch(int surah, int ayah) async {
    final bytes = TranslationRevision.replaced.containsKey('$surah:$ayah')
        ? await _bundled(surah, ayah)
        : await _downloaded(surah, ayah);

    final folder = await _folder();
    await folder.create(recursive: true);
    final file = File('${folder.path}/${surah}_$ayah.ogg');
    await file.writeAsBytes(bytes, flush: true);
    return file.uri.toString();
  }

  /// Ayat yang teksnya diganti punya suara sendiri di dalam aplikasi, karena
  /// berkas di rilis berisi teks King Fahad. Dibuat `pengganti.py`.
  Future<Uint8List> _bundled(int surah, int ayah) async {
    final data = await _assets.load(
      'assets/audio/terjemahan/${surah}_$ayah.ogg',
    );
    return data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
  }

  Future<Uint8List> _downloaded(int surah, int ayah) async {
    final sizes = await (_sizes ??= _loadIndex().then(
      (json) => jsonDecode(json) as Map<String, dynamic>,
    ));
    final ayahs = (sizes['$surah'] as List).cast<int>();
    final start = ayahs.take(ayah - 1).fold(0, (sum, size) => sum + size);
    return _download(surah, start, ayahs[ayah - 1]);
  }

  Future<Uint8List> _download(int surah, int start, int size) async {
    const failure = ApiException(
      'Audio terjemahan gagal dimuat. Periksa koneksi internet.',
    );
    try {
      final response = await _dio.get<Uint8List>(
        '$baseUrl/${'$surah'.padLeft(3, '0')}.bin',
        options: Options(
          responseType: ResponseType.bytes,
          headers: {'Range': 'bytes=$start-${start + size - 1}'},
        ),
      );
      final bytes = response.data;
      // Tanpa 206, isinya bisa audio ayat lain.
      if (response.statusCode != HttpStatus.partialContent ||
          bytes?.length != size) {
        throw failure;
      }
      return bytes!;
    } on DioException {
      throw failure;
    }
  }

  Future<void> discard(String uri) async {
    final file = File.fromUri(Uri.parse(uri));
    if (await file.exists()) await file.delete();
  }

  /// Menghapus semua berkas suara.
  Future<void> clear() async {
    final folder = await _folder();
    if (await folder.exists()) await folder.delete(recursive: true);
  }
}
