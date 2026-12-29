import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../models/prayer_city.dart';

typedef Coordinates = ({double latitude, double longitude});

/// Mencari kabupaten/kota dari koordinat, sepenuhnya di HP: koordinat pengguna
/// tidak dikirim ke mana pun. Datanya dibuat oleh tool/build_prayer_regions.py.
class PrayerCityFinder {
  static const _asset = 'assets/data/prayer_regions.json';

  /// Null jika titiknya jauh dari wilayah Indonesia mana pun.
  Future<PrayerCity?> find(Coordinates at) async {
    final data = await rootBundle.load(_asset);
    final bytes = data.buffer.asUint8List(
      data.offsetInBytes,
      data.lengthInBytes,
    );
    // Di isolate terpisah agar layar tidak tersendat.
    return compute(_find, (bytes, at));
  }

  static PrayerCity? _find((Uint8List, Coordinates) input) =>
      findPrayerCity(utf8.decode(input.$1), input.$2);
}

/// Batas peta disederhanakan dan pulau kecil dihilangkan, jadi titik di luar
/// semua batas memakai wilayah terdekat sampai jarak ini.
const _maxDistanceKm = 40.0;
const _kmPerDegree = 111.2;

@visibleForTesting
PrayerCity? findPrayerCity(String source, Coordinates at) {
  final json = jsonDecode(source) as Map<String, dynamic>;
  final scale = json['scale'] as int;
  final x = at.longitude * scale;
  final y = at.latitude * scale;
  // Satu derajat bujur sedikit lebih pendek jika jauh dari khatulistiwa.
  final shrink = cos(at.latitude * pi / 180);

  Map<String, dynamic>? nearest;
  var nearestSquared = pow(_maxDistanceKm / _kmPerDegree * scale, 2).toDouble();

  for (final region in (json['regions'] as List).cast<Map<String, dynamic>>()) {
    // Lubang (misalnya kota di tengah kabupaten) ikut membalik nilainya.
    var inside = false;

    for (final ring in (region['rings'] as List).cast<List<dynamic>>()) {
      final points = _points(ring);
      var (ax, ay) = points.last;

      for (final (bx, by) in points) {
        if ((ay > y) != (by > y) && x < (bx - ax) * (y - ay) / (by - ay) + ax) {
          inside = !inside;
        }

        final squared = _squaredDistance(
          (ax - x) * shrink,
          ay - y,
          (bx - x) * shrink,
          by - y,
        );
        if (squared < nearestSquared) {
          nearestSquared = squared;
          nearest = region;
        }
        (ax, ay) = (bx, by);
      }
    }

    if (inside) return PrayerCity.fromJson(region);
  }

  return nearest == null ? null : PrayerCity.fromJson(nearest);
}

/// Titik pertama utuh, berikutnya selisih dari titik sebelumnya.
List<(double, double)> _points(List<dynamic> flat) {
  var x = 0.0;
  var y = 0.0;
  return [
    for (var i = 0; i < flat.length; i += 2)
      (x += flat[i] as int, y += flat[i + 1] as int),
  ];
}

/// Kuadrat jarak dari (0, 0) ke ruas garis a-b.
double _squaredDistance(double ax, double ay, double bx, double by) {
  final dx = bx - ax;
  final dy = by - ay;
  final length = dx * dx + dy * dy;
  final t = length == 0
      ? 0.0
      : (-(ax * dx + ay * dy) / length).clamp(0.0, 1.0).toDouble();
  final px = ax + t * dx;
  final py = ay + t * dy;
  return px * px + py * py;
}
