import 'package:geolocator/geolocator.dart';

import 'prayer_city_finder.dart';

/// Alasan kota pengguna tidak dapat ditentukan.
enum LocationIssue {
  denied,

  /// Android tidak akan menampilkan dialog izin lagi.
  deniedForever,
  serviceOff,
  unavailable,
  outsideIndonesia,
}

class LocationException implements Exception {
  const LocationException(this.issue);

  final LocationIssue issue;
}

/// Lokasi HP. Cukup perkiraan (izin COARSE), karena yang dicari hanya kota.
class DeviceLocation {
  /// Dialog izin hanya ditampilkan jika [ask]. Melempar [LocationException].
  Future<Coordinates> current({required bool ask}) async {
    try {
      var permission = await Geolocator.checkPermission();
      if (ask && permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }

      switch (permission) {
        case LocationPermission.deniedForever:
          throw const LocationException(LocationIssue.deniedForever);
        case LocationPermission.denied || LocationPermission.unableToDetermine:
          throw const LocationException(LocationIssue.denied);
        case LocationPermission.whileInUse || LocationPermission.always:
      }

      if (!await Geolocator.isLocationServiceEnabled()) {
        throw const LocationException(LocationIssue.serviceOff);
      }

      final position = await _position();
      return (latitude: position.latitude, longitude: position.longitude);
    } on LocationException {
      rethrow;
    } on LocationServiceDisabledException {
      throw const LocationException(LocationIssue.serviceOff);
    } catch (_) {
      throw const LocationException(LocationIssue.unavailable);
    }
  }

  Future<Position> _position() async {
    try {
      return await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.medium,
          timeLimit: Duration(seconds: 10),
        ),
      );
    } on LocationServiceDisabledException {
      rethrow;
    } catch (_) {
      // Di dalam gedung posisi baru bisa gagal didapat.
      final last = await Geolocator.getLastKnownPosition();
      if (last == null) rethrow;
      return last;
    }
  }

  Future<void> openAppSettings() => Geolocator.openAppSettings();

  Future<void> openLocationSettings() => Geolocator.openLocationSettings();
}
