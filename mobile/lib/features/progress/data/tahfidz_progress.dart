import '../../quran/data/models/juz.dart';
import '../../quran/data/models/surah.dart';
import 'progress_targets.dart';
import 'quran_progress.dart';

/// Bagian surah yang termasuk target. Surah di awal atau akhir juz bisa hanya
/// sebagian.
class SurahPart {
  SurahPart(this.surah, this.firstAyah, this.lastAyah, this.memorized);

  final Surah surah;
  final int firstAyah;
  final int lastAyah;

  /// Ayat yang sudah hafal di seluruh surah, beserta tanggalnya.
  final Map<int, String> memorized;

  int get length => lastAyah - firstAyah + 1;

  Iterable<int> get ayahs =>
      Iterable.generate(length, (index) => firstAyah + index);

  late final int memorizedCount = ayahs.where(memorized.containsKey).length;

  bool get isDone => memorizedCount == length;
}

/// Surah yang sudah dihafal dan kapan terakhir diulang.
typedef ReviewItem = ({Surah surah, int daysAgo, bool wasReviewed});

/// Hitungan hafalan untuk layar, dari tanda di [QuranProgress].
class TahfidzProgress {
  TahfidzProgress(
    this._progress, {
    required this.target,
    required this.surahs,
    required this.today,
  });

  final QuranProgress _progress;
  final TahfidzTarget target;

  /// Seluruh 114 surah, berurutan.
  final List<Surah> surahs;
  final DateTime today;

  /// Urut sesuai pilihan pengguna.
  late final List<SurahPart> parts = () {
    final parts = [
      for (final surah in surahs)
        if (_range(surah) case (final first, final last))
          SurahPart(
            surah,
            first,
            last,
            _progress.marksOf(MarkKind.tahfidz, surah.number),
          ),
    ];
    return target.fromLast ? parts.reversed.toList() : parts;
  }();

  (int, int)? _range(Surah surah) {
    switch (target.scope) {
      case TahfidzScope.quran:
        return (1, surah.numberOfAyahs);
      case TahfidzScope.surah:
        return surah.number == target.number ? (1, surah.numberOfAyahs) : null;
      case TahfidzScope.juz:
        final start = Juz.all[target.number! - 1];
        final next = Juz.all.elementAtOrNull(target.number!);
        final first = surah.number == start.surahNumber ? start.ayahNumber : 1;
        final last = surah.number == next?.surahNumber
            ? next!.ayahNumber - 1
            : surah.numberOfAyahs;
        final isOutside =
            surah.number < start.surahNumber ||
            (next != null && surah.number > next.surahNumber) ||
            last < first;
        return isOutside ? null : (first, last);
    }
  }

  String get title => switch (target.scope) {
    TahfidzScope.juz => 'Juz ${target.number}',
    TahfidzScope.surah => parts.firstOrNull?.surah.nameLatin ?? '',
    TahfidzScope.quran => "Seluruh Al-Qur'an",
  };

  late final int totalVerses = parts.fold(0, (sum, part) => sum + part.length);
  late final int memorizedCount = parts.fold(
    0,
    (sum, part) => sum + part.memorizedCount,
  );
  late final int finishedSurahs = parts.where((part) => part.isDone).length;

  bool get isDone => memorizedCount == totalVerses;
  double get fraction => totalVerses == 0 ? 0 : memorizedCount / totalVerses;
  int get percent => isDone ? 100 : (fraction * 100).round().clamp(0, 99);

  /// Semua hafalan baru hari ini, juga yang di luar target.
  late final int todayCount = () {
    final key = dateKey(today);
    return _progress
        .groupsOf(MarkKind.tahfidz)
        .values
        .expand((verses) => verses.values)
        .where((date) => date == key)
        .length;
  }();

  DateTime get finishesOn => finishDate(
    remaining: totalVerses - memorizedCount,
    doneToday: todayCount,
    daily: target.dailyVerses,
    today: today,
  );

  /// Ayat pertama yang belum hafal menurut urutan target.
  late final ({SurahPart part, int ayah})? next = () {
    for (final part in parts) {
      if (part.isDone) continue;
      return (
        part: part,
        ayah: part.ayahs.firstWhere(
          (ayah) => !part.memorized.containsKey(ayah),
        ),
      );
    }
    return null;
  }();

  /// Ayat baru untuk sekali duduk: dari [next] sampai target hari ini terpenuhi.
  /// Setelah target tercapai, jatahnya kembali penuh.
  late final ({Surah surah, int first, int last})? portion = () {
    final next = this.next;
    if (next == null) return null;
    final (:part, :ayah) = next;
    final left = target.dailyVerses - todayCount;
    final count = left > 0 ? left : target.dailyVerses;

    var last = ayah;
    while (last < part.lastAyah &&
        last - ayah + 1 < count &&
        !part.memorized.containsKey(last + 1)) {
      last++;
    }
    return (surah: part.surah, first: ayah, last: last);
  }();

  bool get hasMemorized => _progress
      .groupsOf(MarkKind.tahfidz)
      .values
      .any((verses) => verses.isNotEmpty);

  /// Hafalan yang belum diulang hari ini, yang paling lama lebih dulu. Hafalan
  /// baru dihitung sebagai pengulangan.
  late final List<ReviewItem> reviews = () {
    final day = DateTime.utc(today.year, today.month, today.day);
    final items = <ReviewItem>[];

    for (final surah in surahs) {
      final dates = _progress.marksOf(MarkKind.tahfidz, surah.number).values;
      if (dates.isEmpty) continue;

      final memorized = dates.reduce((a, b) => a.compareTo(b) > 0 ? a : b);
      final reviewed = _progress.marksOf(MarkKind.murajaah, surah.number)[0];
      final wasReviewed =
          reviewed != null && reviewed.compareTo(memorized) >= 0;
      final last = DateTime.parse(
        '${wasReviewed ? reviewed : memorized}T00:00:00Z',
      );
      final daysAgo = day.difference(last).inDays;
      if (daysAgo > 0) {
        items.add((surah: surah, daysAgo: daysAgo, wasReviewed: wasReviewed));
      }
    }
    return items..sort((a, b) => b.daysAgo.compareTo(a.daysAgo));
  }();
}
