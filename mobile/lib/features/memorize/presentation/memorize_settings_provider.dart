import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/memorize_settings.dart';

final memorizeSettingsProvider =
    AsyncNotifierProvider<MemorizeSettingsNotifier, MemorizeSettings>(
      MemorizeSettingsNotifier.new,
    );

class MemorizeSettingsNotifier extends AsyncNotifier<MemorizeSettings> {
  static const _key = 'salima_memorize_settings';

  @override
  Future<MemorizeSettings> build() async {
    try {
      final saved = (await SharedPreferences.getInstance()).getString(_key);
      if (saved != null) {
        return MemorizeSettings.fromJson(
          jsonDecode(saved) as Map<String, dynamic>,
        );
      }
    } catch (error) {
      debugPrint('Pengaturan hafalan tidak terbaca: $error');
    }
    return const MemorizeSettings();
  }

  Future<void> change(
    MemorizeSettings Function(MemorizeSettings current) update,
  ) async {
    final next = update(await future);
    state = AsyncData(next);
    await (await SharedPreferences.getInstance()).setString(
      _key,
      jsonEncode(next.toJson()),
    );
  }
}
