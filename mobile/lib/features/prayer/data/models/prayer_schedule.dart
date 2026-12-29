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

  factory PrayerSchedule.fromJson(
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

    // Endpoint /today mengembalikan jadwal untuk satu tanggal.
    final entry = jadwal.entries.first;
    final schedule = Map<String, dynamic>.from(entry.value as Map);

    String readTime(String key) => schedule[key]?.toString() ?? '--:--';

    return PrayerSchedule(
      utcOffset: utcOffset,
      city: data['kabko']?.toString() ?? '',
      province: data['prov']?.toString() ?? '',
      date: entry.key.toString(),
      dateLabel: schedule['tanggal']?.toString() ?? entry.key.toString(),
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
