import 'package:dio/dio.dart';

import 'api_config.dart';

class ApiClient {
  late final Dio dio;

  ApiClient() {
    dio = Dio(
      BaseOptions(
        baseUrl: ApiConfig.baseUrl,
        connectTimeout: ApiConfig.connectTimeout,
        receiveTimeout: ApiConfig.receiveTimeout,
        headers: {
          'Accept': 'application/json',
        },
      ),
    );
  }

  Future<Map<String, dynamic>> get(
      String path, {
        Map<String, dynamic>? queryParameters,
      }) async {
    final response = await dio.get(
      path,
      queryParameters: queryParameters,
    );

    final data = response.data;

    if (data is! Map<String, dynamic>) {
      throw const FormatException(
        'Invalid API response format',
      );
    }

    if (data['status'] != true) {
      throw Exception(
        data['message'] ?? 'API request failed',
      );
    }

    return data;
  }
}