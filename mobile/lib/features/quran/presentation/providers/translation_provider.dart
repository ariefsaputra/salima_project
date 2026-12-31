import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../data/models/indonesian_translation.dart';
import '../../data/models/translation_view.dart';

/// Terjemahan pilihan pengguna untuk semua bacaan dan pencarian.
final selectedTranslationProvider =
    AsyncNotifierProvider<SelectedTranslationNotifier, IndonesianTranslation>(
      SelectedTranslationNotifier.new,
    );

class SelectedTranslationNotifier extends AsyncNotifier<IndonesianTranslation> {
  static const _key = 'salima_translation';

  @override
  Future<IndonesianTranslation> build() async {
    try {
      final saved = (await SharedPreferences.getInstance()).getInt(_key);
      for (final translation in IndonesianTranslation.values) {
        if (translation.id == saved) return translation;
      }
    } catch (error) {
      debugPrint('Pilihan terjemahan tidak terbaca: $error');
    }
    return IndonesianTranslation.standard;
  }

  Future<void> select(IndonesianTranslation translation) async {
    state = AsyncData(translation);
    await (await SharedPreferences.getInstance()).setInt(_key, translation.id);
  }
}

/// Terjemahan per ayat atau per kata di bacaan surah.
final translationViewProvider =
    AsyncNotifierProvider<TranslationViewNotifier, TranslationView>(
      TranslationViewNotifier.new,
    );

class TranslationViewNotifier extends AsyncNotifier<TranslationView> {
  static const _key = 'salima_translation_view';

  @override
  Future<TranslationView> build() async {
    try {
      final saved = (await SharedPreferences.getInstance()).getString(_key);
      return TranslationView.values.asNameMap()[saved] ??
          TranslationView.perAyah;
    } catch (error) {
      debugPrint('Tampilan terjemahan tidak terbaca: $error');
      return TranslationView.perAyah;
    }
  }

  Future<void> select(TranslationView view) async {
    state = AsyncData(view);
    await (await SharedPreferences.getInstance()).setString(_key, view.name);
  }
}
