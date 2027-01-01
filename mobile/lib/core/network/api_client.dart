import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'api_config.dart';
import 'api_exception.dart';

final apiClientProvider = Provider<ApiClient>((ref) => ApiClient());

/// Klien untuk backend Salima, dengan amplop `{success, data, message}`.
class ApiClient {
  ApiClient({Dio? dio})
    : dio =
          dio ??
          Dio(
            BaseOptions(
              baseUrl: ApiConfig.baseUrl,
              connectTimeout: ApiConfig.connectTimeout,
              receiveTimeout: ApiConfig.receiveTimeout,
              headers: {'Accept': 'application/json'},
            ),
          );

  final Dio dio;

  /// Mengembalikan seluruh amplop, dengan `data` yang pasti berupa objek.
  Future<Map<String, dynamic>> get(
    String path, {
    Map<String, dynamic>? queryParameters,
  }) => _send<Map<String, dynamic>>(
    path,
    method: 'GET',
    queryParameters: queryParameters,
  );

  /// Seperti [get], untuk data milik pengguna yang mungkin belum ada (null).
  Future<Map<String, dynamic>> getOwned(String path, {required String token}) =>
      _send<Map<String, dynamic>?>(path, method: 'GET', token: token);

  /// Mengembalikan seluruh amplop, dengan `data` yang pasti berupa objek.
  Future<Map<String, dynamic>> put(
    String path, {
    Map<String, dynamic>? body,
    String? token,
  }) => _send<Map<String, dynamic>>(
    path,
    method: 'PUT',
    body: body,
    token: token,
  );

  /// Mengembalikan seluruh amplop. `data` bisa berupa objek atau daftar.
  Future<Map<String, dynamic>> post(
    String path, {
    Map<String, dynamic>? body,
    String? token,
  }) => _send<Object>(path, method: 'POST', body: body, token: token);

  /// Untuk perintah yang tidak mengembalikan data.
  Future<void> postForNothing(String path, {required String token}) =>
      _send<Object?>(path, method: 'POST', token: token);

  /// Untuk penghapusan yang tidak mengembalikan data.
  Future<void> delete(String path, {required String token}) =>
      _send<Object?>(path, method: 'DELETE', token: token);

  Future<Map<String, dynamic>> _send<T extends Object?>(
    String path, {
    required String method,
    Map<String, dynamic>? queryParameters,
    Map<String, dynamic>? body,
    String? token,
  }) async {
    final Object? result;

    try {
      final response = await dio.request<Object?>(
        path,
        data: body,
        queryParameters: queryParameters,
        options: Options(
          method: method,
          headers: {if (token != null) 'Authorization': 'Bearer $token'},
        ),
      );
      result = response.data;
    } on DioException catch (error) {
      final response = error.response;

      if (response == null) {
        throw const ApiException(
          'Tidak dapat terhubung ke server Salima. '
          'Periksa koneksi internet, lalu coba lagi.',
        );
      }

      final data = response.data;
      final message = data is Map ? data['message'] : null;

      throw ApiException(
        message is String && message.isNotEmpty
            ? message
            : 'Server Salima sedang bermasalah. Coba lagi nanti.',
        statusCode: response.statusCode,
      );
    }

    if (result is Map<String, dynamic> &&
        result['success'] == true &&
        result['data'] is T) {
      return result;
    }

    throw const ApiException('Respons server Salima tidak sesuai.');
  }
}
