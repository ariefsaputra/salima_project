/// Kegagalan API dengan pesan yang siap ditampilkan ke pengguna.
class ApiException implements Exception {
  const ApiException(this.message, {this.statusCode});

  final String message;

  /// Null jika server tidak terjangkau.
  final int? statusCode;

  @override
  String toString() => message;
}
