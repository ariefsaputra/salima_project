# Salima

**Teman Baik dalam Kehidupan Muslim.** Aplikasi Android untuk membaca Al-Qur'an dan menemani ibadah harian, dengan backend API sendiri.

Versi terbaru: **1.0.0-beta.17**. APK-nya ada di [halaman rilis](https://github.com/ariefsaputra/salima_project/releases).

## Fitur terbaru

![Khatam, tahfidz, mode hafalan dengan kata awal, mode hafalan tertutup, dan kalender hijriah di aplikasi Salima](docs/images/fitur-terbaru.png)

Dari kiri ke kanan:

- **Progress Mengaji, Khatam:** halaman yang sudah dibaca, target harian, grafik 7 hari, dan peta 30 juz.
- **Progress Mengaji, Tahfidz:** target hafalan, surah yang sudah hafal, dan daftar surah yang waktunya diulang.
- **Mode hafalan, Kata awal:** hanya awal setiap ayat yang terlihat. Ketuk ayat untuk membukanya.
- **Mode hafalan, Tertutup:** seluruh ayat ditutup untuk dibaca dari ingatan.
- **Kalender Hijriah:** puasa sunnah dan dua hari raya, beserta hadisnya.

## Fitur

### Al-Qur'an

![Mushaf, bacaan per surah, arti kata, pencarian ayat, dan tafsir](docs/images/al-quran.png)

*Mushaf, bacaan per surah, arti kata, pencarian ayat, dan tafsir.*

- Mushaf Madinah 604 halaman dengan font QCF V2, 15 baris per halaman.
- Daftar surah dan juz, dengan pencarian nama atau nomor surah.
- Detail surah dengan terjemahan King Fahad Quran Complex, atau Kementerian Agama RI lewat Pengaturan. Bisa juga ditampilkan per kata, dengan arti di bawah setiap kata Arab.
- Murottal per ayat dengan pilihan qari: putar berurutan sampai surah-surah berikutnya, pilih surah di halaman mushaf yang memuat beberapa surah, ulangi ayat, dan sorotan pada ayat yang dibaca.
- Unduhan murottal per surah dan per qari untuk didengar offline, dengan pilihan hanya lewat Wi-Fi.
- Terjemahan King Fahad yang dibacakan setelah setiap ayat, dengan suara buatan mesin.
- Ketuk kata di mushaf atau di bacaan per kata untuk melihat arti, susunan, dan akar katanya, lalu daftar surah dan ayat yang memuat kata seakar.
- Tafsir per ayat dari enam kitab: Al-Mukhtashar (Indonesia), Ibnu Katsir (Inggris dan Arab), As-Sa'di, Al-Qurthubi, dan Ath-Thabari (Arab).
- Pencarian ayat menurut kata dalam terjemahan, teks Arab, atau nomor ayat, serta pencarian surah.
- Bookmark dan terakhir dibaca. Keduanya tersimpan di HP, lalu disinkronkan ke server tanpa perlu login.
- Progress Mengaji: khatam, target harian, hafalan (tahfidz), dan murajaah. Tersimpan dan disinkronkan seperti bookmark.
- Mode hafalan di mushaf: tulisan ditutup bertahap (kata awal, ayat awal, atau seluruhnya), ayat diulang dengan jeda untuk menirukan, lalu ayat yang hafal ditandai ke Tahfidz.
- Login Google yang opsional dari Profil, supaya bookmark, terakhir dibaca, dan progres mengaji bisa dibuka di HP lain.
- Hapus akun atau data tamu langsung dari Profil.
- Surah dan halaman yang pernah dibuka tetap bisa dibaca saat offline.

### Ibadah harian

![Beranda, jadwal salat, kiblat, dzikir pagi, dan tasbih digital](docs/images/ibadah.png)

*Beranda, jadwal salat, kiblat, dzikir pagi, dan tasbih digital.*

- Jadwal salat dan tanggal hijriah hari ini, mengikuti kabupaten/kota dari lokasi HP.
- Notifikasi 10 menit sebelum lima waktu salat, yang tetap muncul saat aplikasi tertutup atau HP offline.
- Kalender hijriah dengan kriteria MABIMS yang dipakai Kementerian Agama. Hari puasa sunnah, Idulfitri, dan Iduladha ditandai.
- Kompas kiblat dari utara sejati, dengan keterangan akurasi dan getaran saat HP menghadap kiblat.
- Dzikir dan doa dari hadis sahih riwayat Bukhari atau Muslim, lengkap dengan sumbernya, serta doa dari Al-Qur'an.
- Tasbih digital dengan hitungan 33, 100, atau tanpa batas.

## Struktur

| Folder | Isi |
| --- | --- |
| [`web/`](web/README.md) | Backend: Laravel 13, PHP 8.4.1 atau lebih baru. Berisi API `/api/v1`, halaman landing, kebijakan privasi, dan ketentuan. |
| [`mobile/`](mobile/README.md) | Aplikasi: Flutter, dengan target utama Android. |

```mermaid
flowchart LR
    app[Aplikasi Flutter] -->|teks, terjemahan, URL audio, bookmark| api[API Laravel]
    api -->|OAuth2| qf[Quran Foundation API]
    api --> db[(Database)]
    app -->|berkas font dan audio| cdn[CDN Quran Foundation]
    app -->|jadwal salat| mq[MyQuran API]
```

Aplikasi tidak pernah memanggil API Quran Foundation secara langsung, jadi kredensialnya hanya ada di server. Yang diunduh langsung hanya berkas font dan audio, dari URL yang diberikan backend.

## Menjalankan di laptop

Yang dibutuhkan: PHP 8.4.1+, Composer, Node.js, Flutter 3.50.1, dan kredensial [Quran Foundation](https://api-docs.quran.foundation/).

**1. Backend**

```bash
cd web
composer run setup
```

Isi `QF_CLIENT_ID` dan `QF_CLIENT_SECRET` di `web/.env`, lalu:

```bash
php artisan serve
```

Buka <http://127.0.0.1:8000/api/v1/quran/chapters>. Jika daftar surah muncul, backend siap dipakai.

**2. Aplikasi**, di terminal lain dengan emulator Android menyala:

```bash
cd mobile
flutter pub get
flutter run
```

Untuk HP fisik, MySQL, dan data lengkap 114 surah, lihat [README backend](web/README.md) dan [README aplikasi](mobile/README.md).

## Belum tersedia

- Tampilan gelap dan pilihannya di Pengaturan. Warnanya sudah ada (`AppTheme.dark`), tetapi baru layar Pencarian Ayat yang mengikutinya.
- Menu Ilmu.
- Pilihan kota secara manual dan jadwal salat saat offline.
- Murottal di latar belakang.
- Rilis di Play Store. Saat ini APK dibagikan lewat halaman rilis GitHub.

## Sumber data

| Data | Sumber |
| --- | --- |
| Teks, terjemahan, dan murottal Al-Qur'an | [Quran Foundation](https://quran.foundation) |
| Font mushaf | Quran fonts provided by Quran Foundation. |
| Font Uthmani Hafs | King Fahd Glorious Quran Printing Complex |
| Susunan dan akar kata | [Quranic Arabic Corpus](http://corpus.quran.com) 0.4, GNU GPL, dengan teks Arab dari [Tanzil](http://tanzil.info) |
| Suara terjemahan | Buatan mesin dengan model Supertonic 3 dari Supertone |
| Jadwal salat | [MyQuran](https://api.myquran.com) |
| Kalender hijriah | Dihitung dengan kriteria MABIMS, dapat berbeda sehari dari sidang isbat |
| Tafsir bahasa Indonesia | [QuranEnc.com](https://quranenc.com), tanpa perubahan |
| Dzikir, doa, dan hadis puasa | [HadeethEnc.com](https://hadeethenc.com), tanpa perubahan |
| Batas kabupaten/kota | [geoBoundaries](https://www.geoboundaries.org), CC BY 3.0 IGO, bentuknya disederhanakan |
| Ikon | Dibuat khusus untuk Salima, sumbernya di `mobile/tool/icons` |
| Font antarmuka | Inter, Plus Jakarta Sans, dan Noto Naskh Arabic, SIL OFL 1.1 |
