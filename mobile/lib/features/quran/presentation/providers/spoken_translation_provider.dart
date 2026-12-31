import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../data/repositories/translation_voice.dart';

final translationVoiceProvider = Provider<TranslationVoice>(
  (ref) => TranslationVoice(),
);

/// True jika terjemahan ikut dibacakan setelah setiap ayat murottal.
final spokenTranslationProvider =
    AsyncNotifierProvider<SpokenTranslationNotifier, bool>(
      SpokenTranslationNotifier.new,
    );

class SpokenTranslationNotifier extends AsyncNotifier<bool> {
  static const _key = 'salima_spoken_translation';

  @override
  Future<bool> build() async {
    try {
      return (await SharedPreferences.getInstance()).getBool(_key) ?? false;
    } catch (error) {
      debugPrint('Pilihan suara terjemahan tidak terbaca: $error');
      return false;
    }
  }

  /// False jika HP belum punya suara bahasa Indonesia. Pilihannya tidak berubah.
  Future<bool> select(bool enabled) async {
    if (enabled && !await ref.read(translationVoiceProvider).isAvailable()) {
      return false;
    }
    state = AsyncData(enabled);
    await (await SharedPreferences.getInstance()).setBool(_key, enabled);
    return true;
  }
}
