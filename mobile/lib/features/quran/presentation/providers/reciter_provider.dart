import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../data/models/reciter.dart';
import 'quran_provider.dart';

/// Qari yang tersedia di server.
final recitersProvider = FutureProvider.autoDispose<List<Reciter>>(
  (ref) => ref.watch(quranRepositoryProvider).getReciters(),
);

/// Qari pilihan pengguna untuk semua murottal.
final selectedReciterProvider =
    AsyncNotifierProvider<SelectedReciterNotifier, Reciter>(
      SelectedReciterNotifier.new,
    );

class SelectedReciterNotifier extends AsyncNotifier<Reciter> {
  static const _key = 'salima_reciter';

  @override
  Future<Reciter> build() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getString(_key);
      if (saved != null) {
        return Reciter.fromJson(jsonDecode(saved) as Map<String, dynamic>);
      }
    } catch (error) {
      debugPrint('Pilihan qari tidak terbaca: $error');
    }
    return Reciter.standard;
  }

  Future<void> select(Reciter reciter) async {
    state = AsyncData(reciter);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_key, jsonEncode(reciter.toJson()));
  }
}
