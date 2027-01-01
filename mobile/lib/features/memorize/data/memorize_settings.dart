/// Pengaturan mode hafalan yang diingat di HP.
class MemorizeSettings {
  const MemorizeSettings({
    this.hintWords = 1,
    this.repeats = 3,
    this.pausesToEcho = true,
    this.showsTranslation = false,
  });

  static const hintChoices = [1, 2, 3];
  static const repeatChoices = [1, 3, 5, 10, endless];

  /// Ayat diulang sampai pengguna menghentikannya.
  static const endless = 0;

  /// Jumlah kata yang terlihat di awal ayat pada tingkat "Kata awal".
  final int hintWords;

  /// Berapa kali setiap ayat diperdengarkan, atau [endless].
  final int repeats;

  /// Jeda sepanjang ayat setelah setiap bacaan, untuk menirukan.
  final bool pausesToEcho;

  /// Terjemahan ayat yang dibuka ikut ditampilkan.
  final bool showsTranslation;

  MemorizeSettings copyWith({
    int? hintWords,
    int? repeats,
    bool? pausesToEcho,
    bool? showsTranslation,
  }) => MemorizeSettings(
    hintWords: hintWords ?? this.hintWords,
    repeats: repeats ?? this.repeats,
    pausesToEcho: pausesToEcho ?? this.pausesToEcho,
    showsTranslation: showsTranslation ?? this.showsTranslation,
  );

  Map<String, dynamic> toJson() => {
    'hint_words': hintWords,
    'repeats': repeats,
    'echo': pausesToEcho,
    'translation': showsTranslation,
  };

  /// Nilai yang tidak dikenal kembali ke bawaan.
  factory MemorizeSettings.fromJson(Map<String, dynamic> json) {
    const standard = MemorizeSettings();
    final hintWords = json['hint_words'];
    final repeats = json['repeats'];

    return MemorizeSettings(
      hintWords: hintChoices.contains(hintWords)
          ? hintWords as int
          : standard.hintWords,
      repeats: repeatChoices.contains(repeats)
          ? repeats as int
          : standard.repeats,
      pausesToEcho: json['echo'] != false,
      showsTranslation: json['translation'] == true,
    );
  }

  static String repeatLabel(int repeats) =>
      repeats == endless ? 'Terus' : '$repeats×';
}
