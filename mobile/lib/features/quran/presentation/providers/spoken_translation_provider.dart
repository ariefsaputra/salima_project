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

  Future<void> select(bool enabled) async {
    state = AsyncData(enabled);
    await (await SharedPreferences.getInstance()).setBool(_key, enabled);
  }
}
