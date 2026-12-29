/// Kabupaten/kota yang jadwal salatnya tersedia di MyQuran.
class PrayerCity {
  const PrayerCity({
    required this.id,
    required this.name,
    required this.utcOffset,
  });

  /// Dipakai selama lokasi pengguna belum pernah diketahui.
  static const fallback = PrayerCity(
    id: 'eda80a3d5b344bc40f3bc04f65b7a357',
    name: 'KOTA KEDIRI',
    utcOffset: 7,
  );

  final String id;
  final String name;

  /// 7 untuk WIB, 8 untuk WITA, 9 untuk WIT.
  final int utcOffset;

  factory PrayerCity.fromJson(Map<String, dynamic> json) => PrayerCity(
    id: json['id'] as String,
    name: json['name'] as String,
    utcOffset: json['utc_offset'] as int,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'utc_offset': utcOffset,
  };

  @override
  bool operator ==(Object other) =>
      other is PrayerCity &&
      other.id == id &&
      other.name == name &&
      other.utcOffset == utcOffset;

  @override
  int get hashCode => Object.hash(id, name, utcOffset);
}

/// Singkatan zona waktu Indonesia.
String zoneLabel(int utcOffset) => switch (utcOffset) {
  8 => 'WITA',
  9 => 'WIT',
  _ => 'WIB',
};

/// Jam dinding saat ini di kota dengan [utcOffset], apa pun zona waktu HP.
DateTime nowAt(int utcOffset) {
  final there = DateTime.now().toUtc().add(Duration(hours: utcOffset));
  return DateTime(
    there.year,
    there.month,
    there.day,
    there.hour,
    there.minute,
    there.second,
  );
}
