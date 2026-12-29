import 'dart:convert';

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

class Account {
  const Account({required this.key, required this.token});

  /// Penanda akun ini di HP. Bukan id dari server, karena id yang sama bisa
  /// muncul lagi untuk akun lain setelah database server dibuat ulang.
  final String key;
  final String token;
}

/// Akun tamu yang dibuat otomatis. Tokennya satu-satunya jalan ke data di
/// server, dan server hanya mengirimnya sekali.
class AccountRepository {
  AccountRepository(this._api, this._store);

  // Token dari server yang berbeda tidak boleh tertukar.
  static final _storageKey =
      'salima_account_${base64Url.encode(utf8.encode(ApiConfig.baseUrl))}';

  final ApiClient _api;
  final SecureStore _store;
  Account? _current;
  Future<void> _queue = Future.value();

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

    final json = jsonDecode(raw) as Map<String, dynamic>;
    return _current = Account(
      key: json['key'] as String,
      token: json['token'] as String,
    );
  }

  /// Akun yang ada, atau akun tamu baru jika belum ada.
  Future<Account> currentOrGuest() =>
      _inTurn(() async => await _read() ?? await _createGuest());

  Future<Account> _createGuest() async {
    final json = await _api.post('/auth/guest');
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
    );
    await _store.write(
      _storageKey,
      jsonEncode({'key': account.key, 'token': account.token}),
    );
    return account;
  }

  /// Dipanggil saat server menolak token [rejected]. Akun yang sudah diganti
  /// oleh penyimpan data lain tidak ikut terhapus.
  Future<void> forget(Account rejected) => _inTurn(() async {
    if ((await _read())?.key != rejected.key) return;

    _current = null;
    await _store.delete(_storageKey);
  });
}
