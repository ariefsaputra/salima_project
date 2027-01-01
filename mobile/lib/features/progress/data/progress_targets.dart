sealed class ProgressTarget {
  const ProgressTarget({required this.updatedAt, required this.isSynced});

  final DateTime updatedAt;
  final bool isSynced;

  /// Nama target ini di backend.
  String get kind;

  Map<String, dynamic> get settings;

  Map<String, dynamic> toJson() => {
    ...settings,
    'updated_at': updatedAt.toIso8601String(),
  };

  Map<String, dynamic> toStorage() => {...toJson(), 'synced': isSynced};
}

class KhatamTarget extends ProgressTarget {
  const KhatamTarget({
    required this.dailyPages,
    required super.updatedAt,
    super.isSynced = false,
  });

  /// Null jika pengguna memilih tanpa target.
  final int? dailyPages;

  @override
  String get kind => 'khatam';

  @override
  Map<String, dynamic> get settings => {'daily_pages': dailyPages};

  KhatamTarget unsynced() =>
      KhatamTarget(dailyPages: dailyPages, updatedAt: updatedAt);

  /// Yang dari server tidak menyebut `synced`.
  factory KhatamTarget.fromJson(Map<String, dynamic> json) => KhatamTarget(
    dailyPages: json['daily_pages'] as int?,
    updatedAt: DateTime.parse(json['updated_at'] as String).toUtc(),
    isSynced: json['synced'] as bool? ?? true,
  );
}

/// Bagian Al-Qur'an yang ingin dihafal.
enum TahfidzScope { juz, surah, quran }

class TahfidzTarget extends ProgressTarget {
  const TahfidzTarget({
    required this.scope,
    required this.number,
    required this.fromLast,
    required this.dailyVerses,
    required super.updatedAt,
    super.isSynced = false,
  });

  final TahfidzScope scope;

  /// Nomor juz atau surah. Null untuk seluruh Al-Qur'an.
  final int? number;

  /// Menghafal dari surah terakhir, misalnya An-Nas dulu di juz 30.
  final bool fromLast;
  final int dailyVerses;

  @override
  String get kind => 'tahfidz';

  @override
  Map<String, dynamic> get settings => {
    'scope': scope.name,
    'number': number,
    'from_last': fromLast,
    'daily_verses': dailyVerses,
  };

  TahfidzTarget unsynced() => TahfidzTarget(
    scope: scope,
    number: number,
    fromLast: fromLast,
    dailyVerses: dailyVerses,
    updatedAt: updatedAt,
  );

  factory TahfidzTarget.fromJson(Map<String, dynamic> json) => TahfidzTarget(
    scope: TahfidzScope.values.byName(json['scope'] as String),
    number: json['number'] as int?,
    fromLast: json['from_last'] as bool,
    dailyVerses: json['daily_verses'] as int,
    updatedAt: DateTime.parse(json['updated_at'] as String).toUtc(),
    isSynced: json['synced'] as bool? ?? true,
  );
}

/// Perkiraan hari selesai jika target harian dipenuhi mulai hari ini.
DateTime finishDate({
  required int remaining,
  required int doneToday,
  required int daily,
  required DateTime today,
}) {
  final afterToday = remaining - (daily - doneToday).clamp(0, daily);
  final days = afterToday <= 0 ? 0 : (afterToday / daily).ceil();
  return DateTime(today.year, today.month, today.day + days);
}
