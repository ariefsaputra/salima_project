/// Pengganti atau catatan dari server untuk ayat sifat Allah yang ditakwil
/// terjemahan King Fahad.
class TranslationRevision {
  const TranslationRevision({required this.text, required this.remark});

  /// Null jika belum ada terjemahan pengganti, jadi teks aslinya tetap tampil.
  final String? text;

  /// Sumber pengganti atau catatan, untuk ditampilkan di bawah terjemahan.
  final String remark;

  /// Ayat King Fahad yang punya pengganti atau catatan di server
  /// (`web/config/quran_translation.php`).
  static final verses = {...replaced.keys, '18:28', '23:27', '76:9'};

  static const _saadi = 'Tafsir As-Sa\'di';
  static const _sabiq = 'Sabiq';

  /// Nama terjemahan pengganti per ayat.
  static const replaced = {
    '2:272': _sabiq,
    '6:52': _saadi,
    '11:37': _saadi,
    '13:22': _saadi,
    '20:39': _saadi,
    '30:38': _saadi,
    '30:39': _saadi,
    '36:71': _sabiq,
    '52:48': _saadi,
    '54:14': _saadi,
    '92:20': _sabiq,
  };

  /// Membaca `revision` milik satu [translation] dari server, jika ada.
  static TranslationRevision? of(Map<String, dynamic>? translation) {
    final json = translation?['revision'] as Map<String, dynamic>?;
    if (json == null) return null;

    final source = json['source'] as Map<String, dynamic>?;
    return TranslationRevision(
      text: json['text'] as String?,
      remark: source == null
          ? json['note'] as String
          : 'Terjemahan ayat ini: ${source['name']}, ${source['publisher']} '
                'versi ${source['version']}'
                '${json['adapted'] == true ? ', disesuaikan Salima' : ''}.',
    );
  }
}
