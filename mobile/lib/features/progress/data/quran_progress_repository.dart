import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/network/api_client.dart';
import '../../../core/network/api_exception.dart';
import 'progress_targets.dart';
import 'quran_progress.dart';

class QuranProgressRepository {
  QuranProgressRepository(this._api);

  /// Batas backend untuk satu permintaan.
  static const maxChanges = 500;

  static const _storageKey = 'salima_quran_progress';

  final ApiClient _api;

  Future<QuranProgress> load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_storageKey);
    if (raw == null) return QuranProgress();

    try {
      return QuranProgress.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      // Data rusak tidak boleh menggagalkan layar. Salinannya disimpan, karena
      // bisa jadi belum sempat terkirim ke server.
      await prefs.setString('${_storageKey}_rusak', raw);
      await prefs.remove(_storageKey);
      return QuranProgress();
    }
  }

  Future<void> save(QuranProgress progress) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_storageKey, jsonEncode(progress.toJson()));
  }

  /// Mengirim perubahan, lalu mengembalikan seluruh progres di server.
  Future<QuranProgress> sync(
    String token,
    Map<MarkKey, MarkChange> changes,
    List<ProgressTarget> targets,
  ) async {
    final json = await _api.post(
      '/me/quran/progress/sync',
      token: token,
      body: {
        'changes': [
          for (final MapEntry(:key, :value) in changes.entries)
            QuranProgress.changeToJson(key, value),
        ],
        if (targets.isNotEmpty)
          'targets': {
            for (final target in targets) target.kind: target.toJson(),
          },
      },
    );

    try {
      return QuranProgress.fromJson(json['data'] as Map<String, dynamic>);
    } catch (_) {
      throw const ApiException('Progres mengaji dari server tidak sesuai.');
    }
  }
}
