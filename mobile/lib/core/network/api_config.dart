class ApiConfig {
  ApiConfig._();

  static const String baseUrl =
      'https://api.myquran.com/v3';

  static const Duration connectTimeout =
  Duration(seconds: 15);

  static const Duration receiveTimeout =
  Duration(seconds: 15);
}