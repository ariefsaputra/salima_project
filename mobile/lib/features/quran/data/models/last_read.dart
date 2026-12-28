class LastRead {
  final int surahNumber;
  final int ayahNumber;
  final String surahName;
  final DateTime updatedAt;

  const LastRead({
    required this.surahNumber,
    required this.ayahNumber,
    required this.surahName,
    required this.updatedAt,
  });

  Map<String, dynamic> toJson() {
    return {
      'surahNumber': surahNumber,
      'ayahNumber': ayahNumber,
      'surahName': surahName,
      'updatedAt': updatedAt.toIso8601String(),
    };
  }

  factory LastRead.fromJson(Map<String, dynamic> json) {
    return LastRead(
      surahNumber: json['surahNumber'] as int,
      ayahNumber: json['ayahNumber'] as int,
      surahName: json['surahName'] as String,
      updatedAt: DateTime.parse(json['updatedAt'] as String),
    );
  }
}