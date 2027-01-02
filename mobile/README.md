# Salima: Aplikasi Flutter

Aplikasi Android Salima. Daftar fitur dan gambaran proyek ada di [README utama](../README.md).

Proyek ini memakai Flutter 3.50.1. Kompas kiblat dan pengingat salat hanya berjalan di Android.

## Menjalankan

Jalankan [backend](../web/README.md) lebih dulu. Alamat bawaan aplikasi adalah `http://10.0.2.2:8000/api/v1`, yaitu `php artisan serve` di laptop jika dilihat dari emulator Android.

**Emulator**

```bash
flutter pub get
flutter run
```

**HP lewat kabel USB**

```bash
adb reverse tcp:8000 tcp:8000
flutter run --dart-define=SALIMA_API_URL=http://127.0.0.1:8000/api/v1
```

**HP di Wi-Fi yang sama.** Jalankan backend dengan `php artisan serve --host=0.0.0.0`, lalu:

```bash
flutter run --dart-define=SALIMA_API_URL=http://<IP laptop>:8000/api/v1
```

**Versi rilis** wajib diberi alamat server HTTPS:

```bash
flutter build apk --release --dart-define=SALIMA_API_URL=https://<server>/api/v1
```

### Kunci rilis

Build rilis ditandatangani dengan kunci yang disebut di `android/key.properties`. File itu dan keystore-nya diabaikan Git dan tidak boleh dibagikan. Tanpa `key.properties`, build memakai kunci debug dan hanya cocok untuk dicoba sendiri.

```properties
storeFile=C:/Users/<nama>/salima-keys/salima-release.jks
storePassword=...
keyAlias=salima
keyPassword=...
```

- **Cadangkan keystore dan kata sandinya.** Jika hilang, aplikasi yang sudah terpasang tidak bisa diperbarui, hanya dihapus lalu dipasang ulang.
- **Login Google** memerlukan client Android tersendiri dengan SHA-1 kunci ini.
- **HP yang masih memakai versi berkunci debug** harus menghapus aplikasinya dulu. Data di HP, termasuk bookmark tamu, ikut terhapus. Bookmark akun Google aman di server.

Setiap rilis menaikkan `version` di `pubspec.yaml`, termasuk angka setelah `+`, dan versi di `about_screen.dart`.

Jika hanya surah 1 dan 2 yang muncul, backend masih memakai data PRELIVE. Setelah backend dipindah ke PRODUCTION, tarik daftar surah ke bawah untuk memuat ulang, karena aplikasi menyimpannya sampai 7 hari.

Login Google mengikuti pengaturan di server, jadi aplikasi tidak perlu dibangun ulang. Langkahnya ada di [README backend](../web/README.md#login-google).

**Pengingat salat** menyala sejak awal dan dapat dimatikan di Profil, menu Pengaturan. Setiap aplikasi dibuka, jadwal 30 hari ke depan dipasang di HP, jadi pengingat berhenti jika aplikasi tidak dibuka selama 30 hari. HP Xiaomi, Oppo, dan Vivo dapat menghentikannya lebih cepat, misalnya setelah HP dinyalakan ulang atau Salima diperbarui, kecuali "Mulai otomatis" dinyalakan dan penghemat baterai untuk Salima dimatikan.

## Struktur

| Folder | Isi |
| --- | --- |
| `lib/core/` | Tema, ikon, jaringan, penyimpanan, akun, dan widget bersama |
| `lib/features/` | Satu folder per fitur: `quran`, `prayer`, `qibla`, `dzikir`, `home`, dan lainnya |
| `assets/data/` | Data dzikir, kalender hijriah, dan batas wilayah, dibuat oleh skrip di `tool/` |
| `test/` | Tes unit dan tes layar |

State dikelola dengan Riverpod dan permintaan jaringan dengan Dio.

## Aturan data

- **Dzikir dan doa** hanya dari hadis sahih riwayat Bukhari atau Muslim. Jangan mengubah `assets/data/dzikir.json` dengan tangan. Ubah `tool/build_dzikir.py`, lalu jalankan `python3 tool/build_dzikir.py`.
- **Kalender hijriah** dibuat oleh `tool/build_hijri_calendar.py`. Jika sidang isbat menetapkan tanggal lain, isi `DECIDED` di skrip itu, jalankan lagi, lalu rilis pembaruan. Jangan mengubah `assets/data/hijri_calendar.json` dengan tangan.
- **Batas wilayah** dibuat oleh `tool/build_prayer_regions.py`, yang memerlukan `pip install 'shapely>=2.1'`.
- **Ikon aplikasi** dibuat dari `assets/images/salima_symbol.png` oleh `tool/build_launcher_icons.py`.
- **Font mushaf** berbeda untuk setiap halaman. Aplikasi mengunduhnya sekali per halaman, lalu menyimpannya di HP.
- **Lokasi** hanya dipakai di HP untuk mencari kota dan arah kiblat. Koordinatnya tidak dikirim ke server mana pun.
- **Kredit sumber data** ada di layar Tentang Aplikasi. Perbarui layar itu jika menambah sumber baru.

## Tes

```bash
flutter analyze
flutter test
```

Penjadwal pengingat salat di sisi Android punya tes sendiri. Jalankan setelah `flutter build apk`, yang membuat `gradlew`:

```bash
cd android
./gradlew :app:testDebugUnitTest
```
