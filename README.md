# NuwoPos Mobile (Flutter)

Aplikasi mobile Android & iOS untuk **NuwoPos** (Kasir POS 3 Langkah, Dashboard Owner & Laba Kotor HPP, Stok Opname, dan Absensi Geofencing), terhubung ke **Mobile API** (`/api/mobile/v1`).

## Cara Menjalankan di Komputer dengan Flutter SDK

1. Masuk ke folder `mobile-app` lalu buat kerangka folder `android/` & `ios/` bawaan Flutter:
   ```sh
   cd mobile-app
   flutter create . --platforms=android,ios
   flutter pub get
   ```
2. Pastikan izin GPS ditambahkan untuk fitur Absensi Geofencing:
   - **Android (`android/app/src/main/AndroidManifest.xml`):** tambahkan `ACCESS_FINE_LOCATION` dan `ACCESS_COARSE_LOCATION`.
   - **iOS (`ios/Runner/Info.plist`):** tambahkan `NSLocationWhenInUseUsageDescription`.
3. Jalankan aplikasi di emulator atau HP Android:
   ```sh
   flutter run
   ```
   *(Secara bawaan sudah mengarah ke `https://nuwopos-stg.217.217.46.219.sslip.io/api/mobile/v1`.)*

