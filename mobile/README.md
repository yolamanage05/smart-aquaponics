# Aplikasi Mobile Smart Campus (Flutter)

Tema biru-putih dan fitur mengikuti dashboard web. Datanya dari server yang sama (`server.js`), jadi perintah dan
ambang batas yang diubah di aplikasi ikut berubah di web, dan sebaliknya.

## Menjalankan
1. Di folder utama proyek: `npm install` lalu `npm start`.
2. Di folder ini (Windows: pakai Git Bash): `bash setup-android.sh` lalu `flutter run`.
3. Isi **Alamat server** di layar login:
   - Emulator Android: `http://10.0.2.2:3000`
   - HP asli: `http://IP-LAPTOP:3000` (cek dengan `ipconfig`; HP dan laptop harus satu Wi-Fi,
     dan firewall laptop mengizinkan port 3000)

Login awal sama dengan web: `admin` / `admin123`.

## Membuat APK
`flutter build apk --release`, hasilnya di `build/app/outputs/flutter-apk/app-release.apk`.

Tanpa memasang Flutter: push ke GitHub, buka tab **Actions → Build APK**, lalu unduh artifact `smart-campus-apk`.

## Beda dengan web
- Unduh CSV diganti **Salin CSV** (ke clipboard).
- Sesi dan status "sudah dibaca" notifikasi tidak disimpan setelah aplikasi ditutup.
- APK dari langkah di atas ditandatangani dengan kunci debug: cukup untuk demo, bukan untuk Play Store.
- Koneksi memakai HTTP biasa: pakai di jaringan lokal saja.
