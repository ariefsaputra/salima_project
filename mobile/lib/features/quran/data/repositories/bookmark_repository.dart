import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../../../../core/network/api_client.dart';
import '../../../../core/network/api_exception.dart';
import '../models/bookmark.dart';

class BookmarkRepository {
  BookmarkRepository(this._api);

  /// Batas backend untuk satu permintaan.
  static const maxChanges = 500;

  static const _storageKey = 'salima_bookmarks';

  final ApiClient _api;

  Future<BookmarkCollection> load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_storageKey);
    if (raw == null) return BookmarkCollection();

    try {
      return BookmarkCollection.fromJson(
        jsonDecode(raw) as Map<String, dynamic>,
      );
    } catch (_) {
      // Data rusak tidak boleh menggagalkan layar. Salinannya disimpan, karena
      // bisa jadi belum sempat terkirim ke server.
      await prefs.setString('${_storageKey}_rusak', raw);
      await prefs.remove(_storageKey);
      return BookmarkCollection();
    }
  }

  Future<void> save(BookmarkCollection bookmarks) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_storageKey, jsonEncode(bookmarks.toJson()));
  }

  /// Mengirim [changes], lalu mengembalikan seluruh bookmark di server.
  Future<List<Bookmark>> sync(String token, List<Bookmark> changes) async {
    final json = await _api.post(
      '/me/quran/bookmarks/sync',
      token: token,
      body: {
        'changes': [
          for (final change in changes)
            {
              'verse_key': change.verseKey,
              'deleted': change.isDeleted,
              'updated_at': change.updatedAt.toIso8601String(),
            },
        ],
      },
    );

    try {
      return [
        for (final item in json['data'] as List)
          Bookmark.fromJson(item as Map<String, dynamic>, isSynced: true),
      ];
    } catch (_) {
      throw const ApiException('Data bookmark dari server tidak sesuai.');
    }
  }
}
