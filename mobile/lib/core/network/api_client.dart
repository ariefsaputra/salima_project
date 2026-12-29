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

  /// Mengembalikan isi `data` dari respons.
  Future<Map<String, dynamic>> get(
    String path, {
    Map<String, dynamic>? queryParameters,
  }) async {
    final Object? body;

    try {
      final response = await dio.get<Object?>(
        path,
        queryParameters: queryParameters,
      );
      body = response.data;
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

    if (body is Map<String, dynamic> &&
        body['success'] == true &&
        body['data'] is Map<String, dynamic>) {
      return body['data'] as Map<String, dynamic>;
    }

    throw const ApiException('Respons server Salima tidak sesuai.');
  }
}
