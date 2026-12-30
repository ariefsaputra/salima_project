import 'reciter.dart';

/// Pengenal satu unduhan: surah dari satu qari.
typedef DownloadKey = ({int reciterId, int surahNumber});

/// Murottal satu surah yang disimpan pengguna di HP.
class RecitationDownload {
  const RecitationDownload({
    required this.reciter,
    required this.surahNumber,
    required this.surahName,
    required this.ayahCount,
    required this.total,
    this.files = const {},
    this.bytes = 0,
    this.checkedAt,
  });

  final Reciter reciter;
  final int surahNumber;
  final String surahName;
  final int ayahCount;

  /// Jumlah berkas saat lengkap, termasuk basmalah pembuka.
  final int total;

  /// URL asal setiap berkas yang sudah tersimpan, per nomor ayat. Nomor 0 adalah
  /// basmalah pembuka.
  final Map<int, String> files;
  final int bytes;

  /// Terakhir kali daftarnya dicocokkan dengan server.
  final DateTime? checkedAt;

  DownloadKey get key => (reciterId: reciter.id, surahNumber: surahNumber);

  bool get isComplete => files.isNotEmpty && files.length == total;

  RecitationDownload copyWith({
    int? total,
    Map<int, String>? files,
    int? bytes,
    DateTime? checkedAt,
  }) => RecitationDownload(
    reciter: reciter,
    surahNumber: surahNumber,
    surahName: surahName,
    ayahCount: ayahCount,
    total: total ?? this.total,
    files: files ?? this.files,
    bytes: bytes ?? this.bytes,
    checkedAt: checkedAt ?? this.checkedAt,
  );

  factory RecitationDownload.fromJson(Map<String, dynamic> json) =>
      RecitationDownload(
        reciter: Reciter.fromJson(json['reciter'] as Map<String, dynamic>),
        surahNumber: json['surah'] as int,
        surahName: json['surah_name'] as String,
        ayahCount: json['ayah_count'] as int,
        total: json['total'] as int,
        files: {
          for (final MapEntry(:key, :value) in (json['files'] as Map).entries)
            int.parse(key as String): value as String,
        },
        bytes: json['bytes'] as int,
        checkedAt: DateTime.tryParse(json['checked_at'] as String? ?? ''),
      );

  Map<String, dynamic> toJson() => {
    'reciter': reciter.toJson(),
    'surah': surahNumber,
    'surah_name': surahName,
    'ayah_count': ayahCount,
    'total': total,
    'files': {
      for (final MapEntry(:key, :value) in files.entries) '$key': value,
    },
    'bytes': bytes,
    'checked_at': checkedAt?.toUtc().toIso8601String(),
  };
}

/// Ukuran berkas untuk dibaca pengguna, misalnya "12,5 MB".
String fileSizeLabel(int bytes) {
  final megabytes = bytes / (1024 * 1024);
  if (megabytes >= 1024) {
    return '${(megabytes / 1024).toStringAsFixed(1).replaceAll('.', ',')} GB';
  }
  return '${megabytes.toStringAsFixed(1).replaceAll('.', ',')} MB';
}
