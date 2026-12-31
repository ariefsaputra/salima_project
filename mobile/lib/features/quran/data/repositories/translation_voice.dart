import 'package:flutter/services.dart';

import '../../../../core/network/api_exception.dart';

/// Suara bahasa Indonesia di HP, lewat `TranslationVoicePlugin.kt`.
class TranslationVoice {
  static const _methods = MethodChannel('salima/translation_voice');

  Future<bool> isAvailable() async {
    try {
      return await _methods.invokeMethod<bool>('isAvailable') ?? false;
    } on MissingPluginException {
      // Platform selain Android belum didukung.
      return false;
    }
  }

  /// Alamat berkas suara untuk [translation].
  Future<String> synthesize(String translation) async {
    try {
      final uri = await _methods
          .invokeMethod<String>('synthesize', spokenText(translation))
          .timeout(const Duration(minutes: 1));
      return uri!;
    } on PlatformException catch (error) {
      throw ApiException(
        error.code == 'no_voice'
            ? 'HP ini belum punya suara bahasa Indonesia.'
            : 'Terjemahan gagal dibacakan.',
      );
    }
  }

  Future<void> discard(String uri) => _methods.invokeMethod('discard', uri);

  /// Membatalkan yang masih disiapkan dan menghapus semua berkas suara.
  Future<void> clear() => _methods.invokeMethod('clear');

  Future<void> openSettings() => _methods.invokeMethod('openSettings');

  static const _plainLetters = {
    'ā': 'a', 'ī': 'i', 'ū': 'u', //
    'ḥ': 'h', 'ṣ': 's', 'ṡ': 's', 'ṭ': 't', 'ẓ': 'z', 'ż': 'z', 'ḍ': 'd',
    'Ā': 'A', 'Ī': 'I', 'Ū': 'U', //
    'Ḥ': 'H', 'Ṣ': 'S', 'Ṡ': 'S', 'Ṭ': 'T', 'Ẓ': 'Z', 'Ż': 'Z', 'Ḍ': 'D',
    // Huruf Yunani yang dipakai terjemahan King Fahad sebagai "Ḥ".
    'ῌ': 'H',
  };
  static final _marked = RegExp('[${_plainLetters.keys.join()}]');
  static final _ainOrHamza = RegExp("[`'ʻʿʾ‘’]");
  static final _betweenLetters = RegExp(
    r"(?<=\p{L})[`'ʻʿʾ‘’](?=\p{L})",
    unicode: true,
  );

  /// Huruf transliterasi diganti huruf biasa, karena mesin suara mengeja atau
  /// melewatinya. Kata-katanya dan teks yang tampil di layar tidak berubah.
  static String spokenText(String translation) => translation
      .replaceAll('\u00AD', '')
      .replaceAllMapped(_marked, (match) => _plainLetters[match[0]]!)
      .replaceAll(_betweenLetters, '\u0000')
      .replaceAll(_ainOrHamza, '')
      .replaceAll('\u0000', "'");
}
