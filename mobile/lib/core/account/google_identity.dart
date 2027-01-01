import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../network/api_exception.dart';

final googleIdentityProvider = Provider<GoogleIdentity>(
  (ref) => GoogleIdentity(),
);

/// [photo] null jika tidak ada atau gagal diunduh.
typedef GoogleLogin = ({String idToken, Uint8List? photo});

/// Pilihan akun Google dari Android.
class GoogleIdentity {
  static const _maxPhotoBytes = 300 * 1024;

  Future<void>? _ready;

  /// ID token dan foto dari akun yang dipilih pengguna. [clientId] adalah milik
  /// backend, karena backend yang akan memeriksa tokennya.
  Future<GoogleLogin> requestLogin(String clientId) async {
    final google = GoogleSignIn.instance;

    try {
      // Plugin ini hanya boleh disiapkan sekali.
      await (_ready ??= google.initialize(serverClientId: clientId));
      final account = await google.authenticate();
      if (account.authentication.idToken case final token?) {
        return (idToken: token, photo: await _downloadPhoto(account.photoUrl));
      }
      throw const ApiException('Google tidak mengirim data login. Coba lagi.');
    } on GoogleSignInException catch (error) {
      debugPrint('Login Google: $error');
      throw ApiException(messageFor(error));
    }
  }

  /// Login tidak boleh gagal hanya karena fotonya.
  Future<Uint8List?> _downloadPhoto(String? url) async {
    final uri = photoUri(url);
    if (uri == null) return null;

    final dio = Dio();
    try {
      final response = await dio
          .getUri<Uint8List>(
            uri,
            options: Options(responseType: ResponseType.bytes),
          )
          .timeout(const Duration(seconds: 5));
      final bytes = response.data;
      return bytes == null || bytes.isEmpty || bytes.length > _maxPhotoBytes
          ? null
          : bytes;
    } catch (error) {
      debugPrint('Foto profil Google tidak terunduh: $error');
      return null;
    } finally {
      dio.close(force: true);
    }
  }

  /// Google menyebut foto 96 piksel, yang buram di Profil.
  @visibleForTesting
  static Uri? photoUri(String? url) {
    final uri = Uri.tryParse(url ?? '');
    if (uri == null ||
        uri.scheme != 'https' ||
        !uri.host.endsWith('.googleusercontent.com')) {
      return null;
    }
    return Uri.parse(
      uri.toString().replaceFirst(RegExp(r'=s\d+(-c)?$'), '=s192-c'),
    );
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
