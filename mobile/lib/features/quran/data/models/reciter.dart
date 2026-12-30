/// Qari untuk audio per ayat, dari katalog `resources/recitations`. ID-nya tidak
/// berlaku untuk audio satu surah penuh (`chapter-reciters`).
class Reciter {
  const Reciter({required this.id, required this.name, this.style});

  static const standard = Reciter(id: 7, name: 'Mishari Rashid al-\'Afasy');

  final int id;
  final String name;

  /// Gaya bacaan, misalnya Murattal. Sebagian qari tidak punya keterangan ini.
  final String? style;

  String get label => style == null ? name : '$name · $style';

  /// Provider menulis apostrof sebagai "`".
  static String cleanName(String name) => name.replaceAll('`', '\'');

  factory Reciter.fromCatalog(Map<String, dynamic> json) => Reciter(
    id: json['id'] as int,
    name: cleanName(json['reciter_name'] as String),
    style: json['style'] as String?,
  );

  factory Reciter.fromJson(Map<String, dynamic> json) => Reciter(
    id: json['id'] as int,
    name: json['name'] as String,
    style: json['style'] as String?,
  );

  Map<String, dynamic> toJson() => {'id': id, 'name': name, 'style': style};
}
