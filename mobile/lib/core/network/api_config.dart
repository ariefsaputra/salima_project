class ApiConfig {
  ApiConfig._();

  /// Alamat backend Salima. Bawaannya `php artisan serve` di laptop, dilihat
  /// dari emulator Android. Untuk HP fisik atau server lain:
  /// `flutter run --dart-define=SALIMA_API_URL=http://192.168.1.10:8000/api/v1`
  static const String baseUrl = String.fromEnvironment(
    'SALIMA_API_URL',
    defaultValue: 'http://10.0.2.2:8000/api/v1',
  );

  static const Duration connectTimeout = Duration(seconds: 15);

  /// Backend dapat menunggu provider sampai 60 detik saat cache-nya kosong.
  static const Duration receiveTimeout = Duration(seconds: 65);
}
