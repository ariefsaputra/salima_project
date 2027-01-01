import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../network/api_client.dart';
import '../network/api_config.dart';
import '../network/api_exception.dart';
import '../storage/secure_store.dart';

final accountRepositoryProvider = Provider<AccountRepository>((ref) {
  return AccountRepository(
    ref.watch(apiClientProvider),
    ref.watch(secureStoreProvider),
  );
});

/// Akun di HP ini, atau null jika belum ada. Ikut berubah saat akun berganti.
final accountProvider = FutureProvider<Account?>((ref) {
  final accounts = ref.watch(accountRepositoryProvider);
  final changes = accounts.changes.listen((_) => ref.invalidateSelf());
  ref.onDispose(changes.cancel);
  return accounts.current();
});

class Account {
  const Account({
    required this.key,
    required this.token,
    this.google,
    this.photo,
  });

  /// Penanda akun ini di HP. Bukan id dari server, karena id yang sama bisa
  /// muncul lagi untuk akun lain setelah database server dibuat ulang.
  final String key;
  final String token;

  /// Null untuk akun tamu.
  final GoogleProfile? google;

  /// Foto akun Google. Disimpan bersama akunnya, supaya tampil tanpa internet
  /// dan ikut terhapus saat akun keluar atau dihapus. Tidak dikirim ke server.
  final Uint8List? photo;

  Map<String, dynamic> toJson() => {
    'key': key,
    'token': token,
    if (google case final google?)
      'google': {'name': google.name, 'email': google.email},
    if (photo case final photo?) 'photo': base64Encode(photo),
  };

  factory Account.fromJson(Map<String, dynamic> json) => Account(
    key: json['key'] as String,
    token: json['token'] as String,
    google: switch (json['google']) {
      {'name': final String name, 'email': final String? email} => (
        name: name,
        email: email,
      ),
      _ => null,
    },
    photo: switch (json['photo']) {
      final String photo => base64Decode(photo),
      _ => null,
    },
  );
}

typedef GoogleProfile = ({String name, String? email});

/// Akun tamu dibuat otomatis. Tokennya satu-satunya jalan ke data tamu di
/// server, dan server hanya mengirimnya sekali. Akun tamu dapat berubah menjadi
/// akun Google tanpa kehilangan data.
class AccountRepository {
  AccountRepository(this._api, this._store);

  // Token dari server yang berbeda tidak boleh tertukar.
  static final _storageKey =
      'salima_account_${base64Url.encode(utf8.encode(ApiConfig.baseUrl))}';

  final ApiClient _api;
  final SecureStore _store;
  Account? _current;
  Future<void> _queue = Future.value();
  final _changes = StreamController<void>.broadcast();

  /// Berbunyi setiap kali akun di HP ini berganti.
  Stream<void> get changes => _changes.stream;

  /// Bookmark dan terakhir dibaca memakai akun ini bersamaan. Tanpa antrean,
  /// keduanya bisa membuat akun sendiri-sendiri.
  Future<T> _inTurn<T>(Future<T> Function() action) {
    final result = _queue.then((_) => action());
    _queue = result.then<void>((_) {}, onError: (_) {});
    return result;
  }

  /// Null jika belum pernah dibuat.
  Future<Account?> current() => _inTurn(_read);

  Future<Account?> _read() async {
    if (_current case final account?) return account;

    final raw = await _store.read(_storageKey);
    if (raw == null) return null;

    return _current = Account.fromJson(jsonDecode(raw) as Map<String, dynamic>);
  }

  /// Akun yang ada, atau akun tamu baru jika belum ada.
  Future<Account> currentOrGuest() =>
      _inTurn(() async => await _read() ?? await _createGuest());

  Future<Account> _createGuest() async => _save(await _api.post('/auth/guest'));

  /// Client ID yang dipakai untuk membuka pilihan akun Google.
  Future<String> googleClientId() async {
    final json = await _api.get('/auth/google');
    final clientId = (json['data'] as Map)['client_id'];
    if (clientId is String) return clientId;
    throw const ApiException('Respons server Salima tidak sesuai.');
  }

  /// Menukar [idToken] dari Google dengan akun Salima. Data tamu di server ikut
  /// pindah ke akun itu.
  Future<Account> signInWithGoogle(String idToken, {Uint8List? photo}) =>
      _inTurn(() async {
        final guest = await _read();
        return _save(
          await _api.post(
            '/auth/google',
            token: guest?.token,
            body: {'id_token': idToken},
          ),
          photo: photo,
        );
      });

  /// Keluar dari akun Google di HP ini. [clearData] dijalankan sebelum
  /// penyimpan data lain sempat membuat akun tamu baru dan mengirim data
  /// pemilik lama ke sana.
  Future<void> signOut(Future<void> Function() clearData) => _inTurn(() async {
    final account = await _read();
    if (account == null) return;

    try {
      await _api.postForNothing('/auth/logout', token: account.token);
    } on ApiException catch (error) {
      // Token yang sudah tidak berlaku tidak perlu dicabut lagi.
      if (error.statusCode != 401) rethrow;
    }
    await clearData();
    await _delete();
  });

  /// Menghapus akun ini beserta datanya di server, lalu [clearData] di HP.
  /// Jika server gagal menghapus, isi HP tidak diubah.
  Future<void> deleteAccount(Future<void> Function() clearData) => _inTurn(
    () async {
      final account = await _read();
      if (account == null) return;

      try {
        await _api.delete('/me', token: account.token);
      } on ApiException catch (error) {
        if (error.statusCode != 401) rethrow;
        // Token tamu hanya hilang bersama akunnya. Akun Google bisa saja masih
        // ada di server, jadi jangan dilaporkan sudah terhapus.
        if (account.google != null) {
          await _delete();
          throw const ApiException(
            'Sesi akun Google sudah berakhir. Masuk lagi, lalu hapus akun.',
          );
        }
      }
      await clearData();
      await _delete();
    },
  );

  Future<Account> _save(Map<String, dynamic> json, {Uint8List? photo}) async {
    final data = json['data'];
    final token = data is Map ? data['token'] : null;
    if (token is! String) {
      throw const ApiException('Respons server Salima tidak sesuai.');
    }

    // Diingat sebelum disimpan, supaya penyimpanan yang gagal tidak membuat
    // akun baru pada setiap percobaan.
    final account = _current = Account(
      key: DateTime.now().microsecondsSinceEpoch.toString(),
      token: token,
      google: switch ((data as Map)['user']) {
        {
          'is_guest': false,
          'name': final String name,
          'email': final String? email,
        } =>
          (name: name, email: email),
        _ => null,
      },
      photo: photo,
    );
    _changes.add(null);
    await _store.write(_storageKey, jsonEncode(account.toJson()));
    return account;
  }

  /// Dipanggil saat server menolak token [rejected]. Akun yang sudah diganti
  /// oleh penyimpan data lain tidak ikut terhapus.
  Future<void> forget(Account rejected) => _inTurn(() async {
    if ((await _read())?.key != rejected.key) return;
    await _delete();
  });

  Future<void> _delete() async {
    _current = null;
    _changes.add(null);
    await _store.delete(_storageKey);
  }
}
