/// Cara menampilkan terjemahan di bacaan surah.
enum TranslationView {
  perAyah('Per ayat'),
  perWord('Per kata');

  const TranslationView(this.label);

  final String label;
}
