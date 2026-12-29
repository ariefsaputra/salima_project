import 'dart:math';

import '../../prayer/data/repositories/prayer_city_finder.dart'
    show Coordinates;

/// Titik tengah Ka'bah.
const Coordinates kaaba = (latitude: 21.4225, longitude: 39.8262);

/// Arah kiblat dalam derajat dari utara sejati, searah jarum jam (0-360).
///
/// Ini arah lingkaran besar, yaitu jarak terpendek di permukaan bumi.
double qiblaBearing(Coordinates from) {
  final lat = _radians(from.latitude);
  final kaabaLat = _radians(kaaba.latitude);
  final dLon = _radians(kaaba.longitude - from.longitude);

  final y = sin(dLon) * cos(kaabaLat);
  final x = cos(lat) * sin(kaabaLat) - sin(lat) * cos(kaabaLat) * cos(dLon);
  return normalizeDegrees(atan2(y, x) * 180 / pi);
}

/// Jarak ke Ka'bah dalam kilometer.
double distanceToKaaba(Coordinates from) {
  final lat = _radians(from.latitude);
  final kaabaLat = _radians(kaaba.latitude);
  final dLat = kaabaLat - lat;
  final dLon = _radians(kaaba.longitude - from.longitude);

  final h =
      pow(sin(dLat / 2), 2) + cos(lat) * cos(kaabaLat) * pow(sin(dLon / 2), 2);
  return 2 * 6371 * asin(sqrt(min(1, h)));
}

/// 0 sampai kurang dari 360.
double normalizeDegrees(double degrees) => degrees % 360;

/// Putaran terpendek dari [from] ke [to]: positif ke kanan, negatif ke kiri.
double turnBetween(double from, double to) {
  final turn = normalizeDegrees(to - from);
  return turn > 180 ? turn - 360 : turn;
}

String directionName(double bearing) => const [
  'Utara',
  'Timur Laut',
  'Timur',
  'Tenggara',
  'Selatan',
  'Barat Daya',
  'Barat',
  'Barat Laut',
][(normalizeDegrees(bearing) / 45).round() % 8];

double _radians(double degrees) => degrees * pi / 180;
