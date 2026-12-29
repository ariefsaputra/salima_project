/// Menemukan kata yang cocok dengan pencarian, untuk disorot di layar.
///
/// Penyamaan ejaannya mengikuti `SearchTextNormalizer` di backend. Yang disorot
/// selalu satu kata utuh, dan teks aslinya tidak pernah diubah.
class SearchMatcher {
  SearchMatcher(String query)
    : _terms = [
        for (final word in _words.allMatches(query))
          if (_normalize(word[0]!) case final term when term.isNotEmpty) term,
      ];

  static final _words = RegExp(r"[\p{L}\p{N}\p{M}'’‘`]+", unicode: true);
  static final _marks = RegExp(r"[\p{Mn}\p{Lm}'’‘`]+", unicode: true);
  static final _alifs = RegExp('[اء]');

  static const _letters = {
    'أ': 'ا', 'إ': 'ا', 'آ': 'ا', 'ٱ': 'ا', //
    'ؤ': 'و', 'ئ': 'ي', 'ى': 'ي', 'ی': 'ي', 'ک': 'ك', 'ة': 'ه',
    'ā': 'a', 'ī': 'i', 'ū': 'u', 'é': 'e', 'ḥ': 'h', 'ṣ': 's',
    'ḍ': 'd', 'ṭ': 't', 'ẓ': 'z',
  };

  final List<String> _terms;

  /// Panjang kata kunci menurut server, yang meminta minimal dua.
  int get length => _terms.fold(0, (sum, term) => sum + term.length);

  /// Letak kata yang cocok, sebagai `(awal, akhir)`.
  List<(int, int)> matches(String text) {
    final words = [
      for (final word in _words.allMatches(text))
        (word.start, word.end, _normalize(word[0]!)),
    ];
    final found = <(int, int)>{};

    for (final term in _terms) {
      final loose = _withoutAlif(term);

      // Mushaf menulis banyak alif sebagai harakat (ٱلصَّٰبِرِينَ), jadi ejaan
      // tanpa alif dipakai hanya jika ejaan biasa tidak ada di ayat ini.
      for (final test in <bool Function(String)>[
        (word) => word.contains(term),
        if (loose.length >= 2 && loose != term) ...[
          (word) => _withoutAlif(word) == loose,
          (word) => _withoutAlif(word).contains(loose),
        ] else if (loose.length >= 2)
          (word) => _withoutAlif(word).contains(loose),
      ]) {
        final hits = words.where((word) => test(word.$3)).toList();
        if (hits.isEmpty) continue;
        found.addAll(hits.map((word) => (word.$1, word.$2)));
        break;
      }
    }

    return found.toList()..sort((a, b) => a.$1.compareTo(b.$1));
  }

  /// Potongan [text] yang dimulai sedikit sebelum kata pertama yang cocok, agar
  /// kata itu terlihat walaupun teksnya dipotong setelah beberapa baris.
  String excerpt(String text, {required int lead}) {
    final first = matches(text).firstOrNull?.$1 ?? 0;
    if (first <= lead * 2) return text;

    final cut = text.indexOf(' ', first - lead);
    return cut < 0 || cut >= first ? text : '… ${text.substring(cut + 1)}';
  }

  static String _withoutAlif(String word) => word.replaceAll(_alifs, '');

  static String _normalize(String word) => word
      .toLowerCase()
      .split('')
      .map((letter) => _letters[letter] ?? letter)
      .join()
      .replaceAll(_marks, '');
}
