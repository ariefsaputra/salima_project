import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../../../../core/network/api_client.dart';
import '../../../../core/network/api_exception.dart';
import '../models/last_read.dart';

/// Posisi baca di server, yang tidak menyimpan nama surahnya.
typedef ServerLastRead = ({
  int surahNumber,
  int ayahNumber,
  int pageNumber,
  DateTime updatedAt,
});

class LastReadRepository {
  LastReadRepository(this._api);

  static const String _storageKey = 'salima_last_read';
  static const String _path = '/me/quran/last-read';

  final ApiClient _api;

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

    await prefs.setString(_storageKey, jsonEncode(lastRead.toJson()));
  }

  Future<void> clearLastRead() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_storageKey);
  }

  /// Null jika akun ini belum pernah mengirim posisi baca.
  Future<ServerLastRead?> fetch(String token) async {
    final json = await _api.getOwned(_path, token: token);
    return json['data'] == null ? null : _parse(json);
  }

  /// Mengembalikan posisi yang berlaku di server: [lastRead], atau posisi lain
  /// yang lebih baru.
  Future<ServerLastRead> send(String token, LastRead lastRead) async {
    final json = await _api.put(
      _path,
      token: token,
      body: {
        'verse_key': lastRead.verseKey,
        'page_number': lastRead.pageNumber,
        'updated_at': lastRead.updatedAt.toUtc().toIso8601String(),
      },
    );
    return _parse(json);
  }

  static ServerLastRead _parse(Map<String, dynamic> json) {
    try {
      final data = json['data'] as Map<String, dynamic>;
      return (
        surahNumber: data['chapter_id'] as int,
        ayahNumber: data['verse_number'] as int,
        pageNumber: data['page_number'] as int,
        updatedAt: DateTime.parse(data['updated_at'] as String).toUtc(),
      );
    } catch (_) {
      throw const ApiException('Posisi baca dari server tidak sesuai.');
    }
  }
}
