import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../network/api_exception.dart';

final googleIdentityProvider = Provider<GoogleIdentity>(
  (ref) => GoogleIdentity(),
);

/// Pilihan akun Google dari Android.
class GoogleIdentity {
  Future<void>? _ready;

  /// ID token dari akun yang dipilih pengguna. [clientId] adalah milik backend,
  /// karena backend yang akan memeriksa tokennya.
  Future<String> requestIdToken(String clientId) async {
    final google = GoogleSignIn.instance;

    try {
      // Plugin ini hanya boleh disiapkan sekali.
      await (_ready ??= google.initialize(serverClientId: clientId));
      final account = await google.authenticate();
      if (account.authentication.idToken case final token?) return token;
      throw const ApiException('Google tidak mengirim data login. Coba lagi.');
    } on GoogleSignInException catch (error) {
      debugPrint('Login Google: $error');
      throw ApiException(messageFor(error));
    }
  }

  /// Google juga melaporkan "dibatalkan" jika login ditolaknya, misalnya karena
  /// SHA-1 atau nama paket belum terdaftar. Bedanya hanya di keterangannya:
  /// penolakan diawali kode, seperti "[16] Account reauth failed.".
  @visibleForTesting
  static String messageFor(GoogleSignInException error) {
    final description = error.description ?? '';
    final code = RegExp(r'^\[(\d+)\]').firstMatch(description)?.group(1);
    final byUser = description.toLowerCase().contains(
      RegExp(r'cancell?ed by (the )?user'),
    );

    return switch (error.code) {
      GoogleSignInExceptionCode.canceled when code != null && !byUser =>
        'Google menolak login dari versi aplikasi ini (kode $code). '
            'Salima tetap bisa dipakai tanpa akun.',
      GoogleSignInExceptionCode.canceled ||
      GoogleSignInExceptionCode.interrupted => 'Login Google dibatalkan.',
      GoogleSignInExceptionCode.clientConfigurationError ||
      GoogleSignInExceptionCode.providerConfigurationError =>
        'Login Google tidak tersedia di HP ini.',
      _ => 'Login Google gagal. Pastikan ada akun Google di HP ini.',
    };
  }
}
