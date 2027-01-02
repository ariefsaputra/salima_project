# Salima: Backend

API Laravel 13 untuk aplikasi Salima. Backend mengambil data dari Quran Foundation, menyimpannya di cache, dan mengelola bookmark, posisi terakhir dibaca, dan progres mengaji. Gambaran proyek ada di [README utama](../README.md).

## Memasang

Butuh PHP 8.4.1 atau lebih baru, Composer, dan Node.js.

```bash
composer run setup
```

Perintah ini memasang dependensi, membuat `.env`, menjalankan migrasi, dan membangun aset halaman landing. Setelah itu, isi kredensial di `.env` dan jalankan server:

```bash
php artisan serve
```

### Konfigurasi `.env`

| Kunci | Keterangan |
| --- | --- |
| `QF_ENV` | `prelive` (bawaan) atau `production` |
| `QF_CLIENT_ID`, `QF_CLIENT_SECRET` | Kredensial Quran Foundation. PRELIVE dan PRODUCTION memakai pasangan yang berbeda. |
| `QF_RATE_LIMIT` | Batas permintaan `/quran` per menit per IP, bawaannya 120 |
| `GOOGLE_CLIENT_ID` | Client ID login Google, lihat [Login Google](#login-google). Tanpa ini, login Google tidak tersedia. |
| `DB_*` | Bawaannya SQLite |

Jangan pernah memasukkan `.env` ke Git.

Untuk MySQL, buat databasenya lebih dulu, ubah `.env`, lalu jalankan `php artisan migrate`:

```dotenv
DB_CONNECTION=mysql
DB_HOST=127.0.0.1
DB_PORT=3306
DB_DATABASE=salima-backbone
DB_USERNAME=root
DB_PASSWORD=
```

### Mengisi data

```bash
php artisan quran:mushaf-sync
php artisan quran:search-sync
php artisan quran:words-import
php artisan quran:word-texts-sync
```

Yang pertama mengisi `/quran/mushafs`, yang kedua membuat indeks untuk `/quran/search`, yang ketiga mengisi susunan kata untuk `/quran/verses/{verseKey}/words`, dan yang keempat menyimpan teks dan arti kata untuk daftar kata seakar. Endpoint lain berjalan tanpa keempatnya.

**PRELIVE hanya memuat surah 1 dan 2.** Data lengkap 114 surah memerlukan `QF_ENV=production`. Setiap kali `QF_ENV` berubah, mulai ulang server lalu jalankan lagi `quran:mushaf-sync`, `quran:search-sync`, dan `quran:word-texts-sync`, karena isi database tidak dipisah per environment.

### Login Google

Buka [Google Auth Platform](https://console.cloud.google.com/auth/clients), lalu buat dua client OAuth **dalam proyek yang sama**:

1. **Web application**, tanpa mengisi origin atau redirect URI. Client ID-nya diisikan ke `GOOGLE_CLIENT_ID` di `.env`. Client secret tidak dipakai.
2. **Android**, dengan nama paket `com.aufanajah.salima` dan SHA-1 kunci penandatanganan. ID-nya tidak perlu disalin ke mana pun.

SHA-1 kunci debug di laptop terlihat dengan `keytool -list -v -keystore %USERPROFILE%\.android\debug.keystore -alias androiddebugkey -storepass android`. Setiap kunci memerlukan client Android sendiri: laptop lain, kunci rilis, dan kunci Play App Signing.

Jika aplikasi menampilkan "Login Google dibatalkan" padahal akunnya sudah dipilih, biasanya nama paket atau SHA-1 di client Android belum cocok.

## Memasang di cPanel

`https://salima.aufanajah.my.id` berjalan di hosting cPanel tanpa akses terminal. Pemasangannya lewat menu **Git Version Control**:

1. Buat database dan penggunanya di **Manage My Databases**.
2. Clone repo ini ke `repositories/salima_project`, di luar `public_html`.
3. Buka **Manage**, tab **Pull or Deploy**, lalu tekan **Deploy HEAD Commit**. Deploy pertama membuat `web/.env` dari [`deploy/env.production`](deploy/env.production).
4. Isi `DB_PASSWORD`, `QF_CLIENT_ID`, `QF_CLIENT_SECRET`, dan `GOOGLE_CLIENT_ID` di `web/.env` lewat File Manager, lalu deploy sekali lagi.

Untuk memperbarui server, tekan **Update from Remote**, lalu **Deploy HEAD Commit**. Langkah-langkahnya ada di [`deploy/cpanel.sh`](deploy/cpanel.sh). Setiap kali `.env` di server diubah, deploy lagi supaya terbaca.

Hosting tidak punya Node.js, jadi `public/build` ikut disimpan di Git. Jalankan `npm run build` dan commit hasilnya jika tampilan landing berubah.

## Endpoint

Semua alamat diawali `/api/v1`.

### Sistem dan akun

| Metode | Alamat | Fungsi |
| --- | --- | --- |
| GET | `/health` | Status server |
| POST | `/auth/guest` | Membuat akun tamu dan tokennya. Token hanya dikirim sekali. |
| GET | `/auth/google` | Client ID untuk membuka pilihan akun Google |
| POST | `/auth/google` | Masuk dengan `id_token` dari Google. Sertakan token tamu supaya datanya ikut pindah. |
| POST | `/auth/logout` | Mencabut token perangkat ini. Hanya untuk akun Google. |

### Al-Qur'an

Semuanya `GET` dan tidak memerlukan token.

| Alamat | Fungsi |
| --- | --- |
| `/quran/chapters` | Daftar surah. `language`: `id` (bawaan), `en`, `ar`, `ms` |
| `/quran/pages/{page}` | Halaman mushaf 1 sampai 604, beserta URL font-nya |
| `/quran/verses/by-chapter/{chapter}` | Ayat per surah. `page`, `per_page` (maksimum 50) |
| `/quran/verses/by-key/{verseKey}` | Satu ayat, misalnya `2:255` |
| `/quran/verses/by-page/{page}` | Ayat per halaman |
| `/quran/search` | Pencarian ayat. `q` (wajib), `translation` (bawaan 134, juga 33, 39, 85), `chapter`, `page`, `per_page` |
| `/quran/navigation` | Semua jenis navigasi |
| `/quran/navigation/{type}` | `juzs`, `hizbs`, `rub-el-hizbs`, `manzils`, atau `rukus` |
| `/quran/navigation/{type}/{number}/verses` | Ayat dalam satu bagian. `page`, `per_page`, `words` |
| `/quran/mushafs` | Daftar mushaf dan status sinkronisasinya |
| `/quran/mushafs/{id}` | Detail mushaf |
| `/quran/mushafs/{id}/pages` | Pemetaan halaman |
| `/quran/mushafs/{id}/pages/{page}` | Pemetaan satu halaman |
| `/quran/resources/translations` | Katalog terjemahan. `language` |
| `/quran/resources/tafsirs` | Katalog tafsir. `language` |
| `/quran/resources/recitations` | Katalog qari untuk audio per ayat |
| `/quran/resources/chapter-reciters` | Katalog qari untuk audio satu surah penuh |
| `/quran/resources/languages` | Katalog bahasa |
| `/quran/tafsirs` | Kitab tafsir yang ditawarkan aplikasi, dari `config/tafsir.php` |
| `/quran/tafsirs/{id}/verses/{verseKey}` | Tafsir satu ayat. `covers` memuat rentang ayat yang dibahas bersama |
| `/quran/verses/by-chapter/{chapter}/words` | Arti setiap kata untuk bacaan surah per kata. `page`, `per_page` (maks. 50) |
| `/quran/verses/{verseKey}/words` | Arti, susunan, bentuk dasar, dan akar setiap kata |
| `/quran/verses/{verseKey}/words/{position}/related` | Surah dan ayat semua kata yang seakar (`match=root`, bawaan) atau sebentuk (`match=form`). `page`, `per_page` (maks. 50) |
| `/quran/recitations/{id}/verses/{verseKey}` | Audio satu ayat |
| `/quran/recitations/{id}/chapters/{chapter}/verses` | Audio semua ayat dalam satu surah, berurutan |
| `/quran/recitations/{id}/chapters/{chapter}/downloads` | Berkas audio per ayat yang boleh disimpan di HP. Daftar kosong berarti unduhannya harus dihapus |
| `/quran/chapter-reciters/{id}/chapters/{chapter}` | Audio satu surah penuh |

Ketiga endpoint `verses/by-*` menerima `translations` dan `tafsirs` berisi ID yang dipisahkan koma, misalnya `?translations=134,85&tafsirs=169`. Parameter `tafsirs` di sana tidak memuat tafsir yang membahas beberapa ayat sekaligus (misalnya 2:153 di kitab 169), jadi untuk menampilkan tafsir pakailah `/quran/tafsirs`.

Tafsir berbahasa Indonesia berasal dari [QuranEnc.com](https://quranenc.com/en/home/api), karena Quran Foundation belum memilikinya. Isinya tidak boleh diubah, dan sumber serta versinya harus ditampilkan.

Susunan dan akar kata berasal dari [Quranic Arabic Corpus 0.4](http://corpus.quran.com) (Kais Dukes, GNU GPL), dengan teks Arab dari [Tanzil](http://tanzil.info) (CC BY-ND 3.0). Berkas aslinya ada di `database/data/` dan tidak boleh diubah. Arti per kata berasal dari Quran Foundation. Beberapa artinya memuat takwil sifat Allah, jadi tidak dikirim (`is_meaning_hidden`); daftarnya ada di `config/quran_words.php`.

ID dari `recitations` dan `chapter-reciters` **tidak dapat dipertukarkan**, karena berasal dari dua katalog yang berbeda.

### Data pengguna

Memerlukan header `Authorization: Bearer <token>` dari `/auth/guest` atau `/auth/google`.

Saat tamu masuk ke akun Google yang sudah punya data, bookmark keduanya digabung dan posisi baca terbaru yang dipakai. Bacaan tamu masuk ke khatam yang sedang berjalan di akun itu. Akun tamunya lalu dihapus.

| Metode | Alamat | Fungsi |
| --- | --- | --- |
| DELETE | `/me` | Menghapus akun tamu atau akun Google beserta seluruh datanya |
| GET | `/me/quran/bookmarks` | Daftar bookmark |
| PUT | `/me/quran/bookmarks/{verseKey}` | Menyimpan bookmark |
| DELETE | `/me/quran/bookmarks/{verseKey}` | Menghapus bookmark |
| POST | `/me/quran/bookmarks/sync` | Mengirim perubahan yang dibuat saat offline (`changes`, maksimum 500) |
| GET | `/me/quran/last-read` | Posisi terakhir dibaca, atau `null` |
| PUT | `/me/quran/last-read` | Menyimpan posisi (`verse_key`, `page_number`, `updated_at`) |
| GET | `/me/quran/progress` | Progres mengaji: `khatam`, `tahfidz`, `murajaah`, dan `targets` |
| POST | `/me/quran/progress/sync` | Mengirim perubahan yang dibuat saat offline (`changes`, maksimum 500, dan `targets`) |

Jika ada dua perubahan, `updated_at` yang terbaru menang. Waktunya wajib ISO 8601 dengan zona waktu, misalnya `2026-12-29T04:24:05Z`.

Setiap perubahan progres berisi `kind`, `group`, `item`, `marked`, `date` (tanggal di HP), dan `updated_at`:

| `kind` | `group` | `item` |
| --- | --- | --- |
| `khatam` | Khatam ke berapa, mulai dari 1 | Halaman mushaf, 1 sampai 604 |
| `tahfidz` | Nomor surah | Ayat yang sudah dihafal |
| `murajaah` | Nomor surah | Selalu 0; `date` adalah hari terakhir diulang |

Khatam berikutnya dimulai setelah 604 halaman khatam sebelumnya ditandai, jadi nomor yang sama di dua HP adalah khatam yang sama.

### Bentuk respons

Endpoint dari Quran Foundation juga menyertakan `provider`.

```json
{ "success": true, "provider": "quran_foundation", "data": {} }
```

```json
{ "success": false, "message": "Nomor surah harus antara 1 sampai 114." }
```

| Status | Arti |
| --- | --- |
| 401 | Token tidak ada atau tidak berlaku |
| 404 | Data, qari, atau audio tidak ditemukan |
| 422 | Input tidak valid. Rinciannya bisa ada di `errors`. |
| 429 | Terlalu banyak permintaan |
| 502 | Quran Foundation atau Google gagal menjawab |
| 503 | Indeks pencarian belum dibuat, atau login Google belum diatur |

## Tes

```bash
composer test
```

Tes memakai SQLite di memori dan tidak memerlukan kredensial. Tes halaman landing memerlukan aset dari `npm run build`.

## Sebelum produksi

- Atur trusted proxies jika server berada di balik proxy atau CDN, karena batas permintaan dihitung per IP.
- Setel `APP_ENV=production` dan `APP_DEBUG=false`.
