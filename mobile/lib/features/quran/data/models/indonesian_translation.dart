/// Terjemahan Indonesia yang dapat dipilih. [id] berasal dari katalog Quran
/// Foundation, dan keduanya ada di indeks pencarian backend.
enum IndonesianTranslation {
  kingFahad(134, 'King Fahad Quran Complex'),
  kemenag(33, 'Kementerian Agama RI');

  const IndonesianTranslation(this.id, this.label);

  /// Lebih mempertahankan lafaz ayat sifat daripada Kemenag, misalnya "wajah-Nya"
  /// di 28:88.
  static const standard = kingFahad;

  final int id;
  final String label;
}
