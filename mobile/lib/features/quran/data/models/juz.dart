/// Awal setiap juz pada mushaf Madinah 604 halaman (QCF V2).
///
/// Disimpan di aplikasi karena tetap untuk mushaf ini, sehingga pilihan juz
/// langsung tampil saat offline. Nilainya diambil dari `juz_number` dan
/// `v2_page` seluruh 6.236 ayat milik provider.
class Juz {
  const Juz(this.number, this.surahNumber, this.ayahNumber, this.startPage);

  final int number;
  final int surahNumber;
  final int ayahNumber;
  final int startPage;

  static const all = [
    Juz(1, 1, 1, 1),
    Juz(2, 2, 142, 22),
    Juz(3, 2, 253, 42),
    Juz(4, 3, 93, 62),
    Juz(5, 4, 24, 82),
    Juz(6, 4, 148, 102),
    Juz(7, 5, 82, 121),
    Juz(8, 6, 111, 142),
    Juz(9, 7, 88, 162),
    Juz(10, 8, 41, 182),
    Juz(11, 9, 93, 201),
    Juz(12, 11, 6, 222),
    Juz(13, 12, 53, 242),
    Juz(14, 15, 1, 262),
    Juz(15, 17, 1, 282),
    Juz(16, 18, 75, 302),
    Juz(17, 21, 1, 322),
    Juz(18, 23, 1, 342),
    Juz(19, 25, 21, 362),
    Juz(20, 27, 56, 382),
    Juz(21, 29, 46, 402),
    Juz(22, 33, 31, 422),
    Juz(23, 36, 28, 442),
    Juz(24, 39, 32, 462),
    Juz(25, 41, 47, 482),
    Juz(26, 46, 1, 502),
    Juz(27, 51, 31, 522),
    Juz(28, 58, 1, 542),
    Juz(29, 67, 1, 562),
    Juz(30, 78, 1, 582),
  ];
}
