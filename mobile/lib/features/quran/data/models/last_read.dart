class LastRead {
  const LastRead({
    required this.surahNumber,
    required this.ayahNumber,
    required this.surahName,
    required this.pageNumber,
    required this.updatedAt,
  });

  final int surahNumber;
  final int ayahNumber;
  final String surahName;

  /// Halaman mushaf 604.
  final int pageNumber;
  final DateTime updatedAt;

  String get verseKey => '$surahNumber:$ayahNumber';

  LastRead copyWith({DateTime? updatedAt}) => LastRead(
    surahNumber: surahNumber,
    ayahNumber: ayahNumber,
    surahName: surahName,
    pageNumber: pageNumber,
    updatedAt: updatedAt ?? this.updatedAt,
  );

  Map<String, dynamic> toJson() {
    return {
      'surahNumber': surahNumber,
      'ayahNumber': ayahNumber,
      'surahName': surahName,
      'pageNumber': pageNumber,
      // UTC, karena backend menolak waktu tanpa zona.
      'updatedAt': updatedAt.toUtc().toIso8601String(),
    };
  }

  factory LastRead.fromJson(Map<String, dynamic> json) {
    return LastRead(
      surahNumber: json['surahNumber'] as int,
      ayahNumber: json['ayahNumber'] as int,
      surahName: json['surahName'] as String,
      pageNumber: json['pageNumber'] as int,
      updatedAt: DateTime.parse(json['updatedAt'] as String),
    );
  }
}
