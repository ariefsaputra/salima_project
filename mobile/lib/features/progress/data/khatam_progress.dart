import 'dart:math' as math;

import '../../quran/data/models/juz.dart';
import '../../quran/data/models/quran_page.dart';
import 'progress_targets.dart';
import 'quran_progress.dart';

/// Satu khatam. [finishedOn] null jika masih berjalan.
typedef KhatamRecord = ({int number, String startedOn, String? finishedOn});

/// Hitungan khatam untuk layar, dari tanda di [QuranProgress].
class KhatamProgress {
  KhatamProgress(this._progress, {required this.today});

  static const totalPages = MushafPage.totalPages;

  final QuranProgress _progress;
  final DateTime today;

  /// Khatam berikutnya dimulai sendiri setelah 604 halaman terbaca.
  late final int number = () {
    var number = 1;
    while (_progress.marksOf(MarkKind.khatam, number).length == totalPages) {
      number++;
    }
    return number;
  }();

  late final Map<int, String> pages = _progress.marksOf(
    MarkKind.khatam,
    number,
  );

  int get readCount => pages.length;
  double get fraction => readCount / totalPages;

  /// Tidak pernah menampilkan 100% sebelum benar-benar selesai.
  int get percent => (fraction * 100).round().clamp(0, 99);

  int? get dailyPages => _progress.khatamTarget?.dailyPages;

  late final Map<String, int> _perDay = () {
    final counts = <String, int>{};
    for (final pages in _progress.groupsOf(MarkKind.khatam).values) {
      for (final date in pages.values) {
        counts[date] = (counts[date] ?? 0) + 1;
      }
    }
    return counts;
  }();

  int get todayCount => _perDay[dateKey(today)] ?? 0;

  /// Tujuh hari terakhir, hari ini paling akhir.
  late final List<({DateTime date, int count})> week = [
    for (var ago = 6; ago >= 0; ago--)
      if (DateTime(today.year, today.month, today.day - ago) case final date)
        (date: date, count: _perDay[dateKey(date)] ?? 0),
  ];

  DateTime? get finishesOn => dailyPages == null
      ? null
      : finishDate(
          remaining: totalPages - readCount,
          doneToday: todayCount,
          daily: dailyPages!,
          today: today,
        );

  late final List<KhatamRecord> history = [
    for (var number = 1; number <= this.number; number++)
      if (_progress.marksOf(MarkKind.khatam, number).values.toList()
          case final dates when dates.isNotEmpty)
        if (dates..sort() case final sorted)
          (
            number: number,
            startedOn: sorted.first,
            finishedOn: number < this.number ? sorted.last : null,
          ),
  ];

  /// Halaman pertama yang belum terbaca, mulai dari yang terakhir dibuka.
  int nextPage(int? lastReadPage) {
    final start = lastReadPage ?? 1;
    for (var step = 0; step < totalPages; step++) {
      final page = (start - 1 + step) % totalPages + 1;
      if (!pages.containsKey(page)) return page;
    }
    return start;
  }

  int readIn(Iterable<int> wanted) => wanted.where(pages.containsKey).length;

  int get finishedJuz => Juz.all
      .where((juz) => pagesOfJuz(juz.number).every(pages.containsKey))
      .length;

  static List<int> pagesOfJuz(int juz) {
    final end = juz == Juz.all.length ? totalPages : Juz.all[juz].startPage - 1;
    return [
      for (var page = Juz.all[juz - 1].startPage; page <= end; page++) page,
    ];
  }

  static int juzOfPage(int page) =>
      Juz.all.lastWhere((juz) => juz.startPage <= page).number;

  /// Target harian supaya khatam dalam [days] hari.
  static int dailyFor(int days) => math.max(1, (totalPages / days).ceil());
}
