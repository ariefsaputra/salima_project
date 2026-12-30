class PrayerSchedule {
  final String city;

  /// Zona waktu semua jam di jadwal ini: 7 WIB, 8 WITA, 9 WIT.
  final int utcOffset;
  final String province;
  final String date;
  final String dateLabel;

  final String imsak;
  final String subuh;
  final String terbit;
  final String dhuha;
  final String dzuhur;
  final String ashar;
  final String maghrib;
  final String isya;

  const PrayerSchedule({
    required this.city,
    required this.province,
    required this.date,
    required this.dateLabel,
    required this.imsak,
    required this.subuh,
    required this.terbit,
    required this.dhuha,
    required this.dzuhur,
    required this.ashar,
    required this.maghrib,
    required this.isya,
    this.utcOffset = 7,
  });

  /// Untuk endpoint /today, yang mengembalikan jadwal satu tanggal.
  factory PrayerSchedule.fromJson(
    Map<String, dynamic> json, {
    int utcOffset = 7,
  }) => listFromJson(json, utcOffset: utcOffset).first;

  /// Jadwal semua tanggal di [json], misalnya dari endpoint bulanan.
  static List<PrayerSchedule> listFromJson(
    Map<String, dynamic> json, {
    int utcOffset = 7,
  }) {
    if (json['status'] != true) {
      throw const FormatException('API gagal mengambil jadwal sholat.');
    }

    final data = Map<String, dynamic>.from(json['data'] as Map);
    final jadwal = Map<String, dynamic>.from(data['jadwal'] as Map);

    if (jadwal.isEmpty) {
      throw const FormatException('Data jadwal sholat kosong.');
    }

    return [
      for (final MapEntry(key: date, :value) in jadwal.entries)
        PrayerSchedule._fromDay(
          date,
          Map<String, dynamic>.from(value as Map),
          city: data['kabko']?.toString() ?? '',
          province: data['prov']?.toString() ?? '',
          utcOffset: utcOffset,
        ),
    ];
  }

  factory PrayerSchedule._fromDay(
    String date,
    Map<String, dynamic> schedule, {
    required String city,
    required String province,
    required int utcOffset,
  }) {
    String readTime(String key) => schedule[key]?.toString() ?? '--:--';

    return PrayerSchedule(
      utcOffset: utcOffset,
      city: city,
      province: province,
      date: date,
      dateLabel: schedule['tanggal']?.toString() ?? date,
      imsak: readTime('imsak'),
      subuh: readTime('subuh'),
      terbit: readTime('terbit'),
      dhuha: readTime('dhuha'),
      dzuhur: readTime('dzuhur'),
      ashar: readTime('ashar'),
      maghrib: readTime('maghrib'),
      isya: readTime('isya'),
    );
  }
}
