# salima

A new Flutter project.

## Getting Started

This project is a starting point for a Flutter application.

A few resources to get you started if this is your first Flutter project:

- [Learn Flutter](https://docs.flutter.dev/get-started/learn-flutter)
- [Write your first Flutter app](https://docs.flutter.dev/get-started/codelab)
- [Flutter learning resources](https://docs.flutter.dev/reference/learning-resources)

For help getting started with Flutter development, view the
[online documentation](https://docs.flutter.dev/), which offers tutorials,
samples, guidance on mobile development, and a full API reference.

## Menjalankan dengan backend Salima

Aplikasi mengambil data Quran dari backend di folder `web/`. Alamat bawaannya
`http://10.0.2.2:8000/api/v1`, yaitu `php artisan serve` di laptop jika dilihat
dari emulator Android.

Untuk HP fisik di Wi-Fi yang sama, jalankan backend dengan
`php artisan serve --host=0.0.0.0`, lalu:

```bash
flutter run --dart-define=SALIMA_API_URL=http://<IP laptop>:8000/api/v1
```

Versi rilis wajib diberi alamat server HTTPS dengan cara yang sama.
