import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/last_read.dart';

class LastReadRepository {
  static const String _storageKey = 'salima_last_read';

  Future<LastRead?> getLastRead() async {
    final prefs = await SharedPreferences.getInstance();
    final rawData = prefs.getString(_storageKey);

    if (rawData == null) return null;

    try {
      final json = jsonDecode(rawData) as Map<String, dynamic>;
      return LastRead.fromJson(json);
    } catch (_) {
      // Jika data rusak atau format berubah, jangan gagalkan Home.
      await prefs.remove(_storageKey);
      return null;
    }
  }

  Future<void> saveLastRead(LastRead lastRead) async {
    final prefs = await SharedPreferences.getInstance();

    await prefs.setString(
      _storageKey,
      jsonEncode(lastRead.toJson()),
    );
  }

  Future<void> clearLastRead() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_storageKey);
  }
}