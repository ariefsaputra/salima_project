class Surah {
  final int number;
  final String name;
  final String nameLatin;
  final int numberOfAyahs;
  final String translation;
  final String revelation;
  final String description;
  final String? audioUrl;

  const Surah({
    required this.number,
    required this.name,
    required this.nameLatin,
    required this.numberOfAyahs,
    required this.translation,
    required this.revelation,
    required this.description,
    this.audioUrl,
  });

  factory Surah.fromJson(Map<String, dynamic> json) {
    return Surah(
      number: (json['number'] as num).toInt(),
      name: json['name']?.toString() ?? '',
      nameLatin: json['name_latin']?.toString() ?? '',
      numberOfAyahs:
      (json['number_of_ayahs'] as num?)?.toInt() ?? 0,
      translation: json['translation']?.toString() ?? '',
      revelation: json['revelation']?.toString() ?? '',
      description: json['description']?.toString() ?? '',
      audioUrl: json['audio_url']?.toString(),
    );
  }
}