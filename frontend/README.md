# Aplikasi Flutter Pinjam[in]

Frontend Flutter menyediakan aplikasi Android untuk student dan admin Pinjam[in].
Frontend berkomunikasi dengan Laravel melalui REST API; server harus sudah
berjalan dan dapat dijangkau dari emulator atau perangkat.

## Persyaratan

- Flutter SDK dengan Dart yang memenuhi constraint pada `pubspec.yaml`
  (`^3.14.0`). Versi Flutter spesifik tidak dipatok oleh repository.
- Android Studio atau Android SDK, Android platform tools, dan perangkat
  Android/emulator yang telah terdaftar untuk Flutter.
- Backend Laravel dan MySQL yang sudah dikonfigurasi; lihat
  [panduan API](../api/README.md).

## Instalasi dependency

```powershell
Set-Location frontend
flutter pub get
```

## Konfigurasi API

Alamat API diberikan saat menjalankan aplikasi melalui compile-time
`--dart-define` bernama `API_BASE_URL`. Nilai default pada kode adalah
`http://10.0.2.2:8000/api`, yang ditujukan untuk Android Emulator.

Sesuaikan URL berdasarkan cara perangkat terhubung. Gunakan `/api` pada akhir
URL. Jangan menaruh token atau secret pada `--dart-define`.

## Menjalankan di Android Emulator

Jalankan Laravel dari direktori `api` pada terminal pertama:

```powershell
Set-Location api
php artisan serve --host 0.0.0.0 --port 8000
```

Jalankan Flutter pada terminal kedua:

```powershell
Set-Location frontend
flutter run --dart-define=API_BASE_URL=http://10.0.2.2:8000/api
```

`10.0.2.2` adalah alamat host komputer dari Android Emulator. `localhost`
di emulator menunjuk ke emulator itu sendiri, bukan komputer yang menjalankan
Laravel.

## Menjalankan di smartphone melalui Wi-Fi

1. Hubungkan smartphone dan komputer ke jaringan lokal yang sama.
2. Jalankan API dengan `--host 0.0.0.0` pada port yang diizinkan firewall.
3. Cari alamat IP LAN komputer, lalu jalankan Flutter dengan alamat tersebut:

   ```powershell
   Set-Location frontend
   flutter run --dart-define=API_BASE_URL=http://<IP-LAN-KOMPUTER>:8000/api
   ```

Ganti placeholder dengan alamat komputer yang benar. Jangan gunakan
`localhost` atau `10.0.2.2` pada smartphone fisik. Pastikan firewall mengizinkan
koneksi lokal ke port 8000.

## Menjalankan di smartphone melalui ADB Reverse

ADB Reverse meneruskan port perangkat ke port komputer melalui USB:

```powershell
adb devices
adb reverse tcp:8000 tcp:8000
```

Jika PowerShell tidak mengenali `adb`, jalankan executable dari Android SDK
(sesuaikan lokasi jika SDK dipasang di direktori lain):

```powershell
& "$env:LOCALAPPDATA\Android\Sdk\platform-tools\adb.exe" devices
& "$env:LOCALAPPDATA\Android\Sdk\platform-tools\adb.exe" reverse tcp:8000 tcp:8000
```

Aktifkan USB debugging dan setujui otorisasi perangkat jika diminta. Jalankan
API di komputer, lalu gunakan loopback perangkat:

```powershell
Set-Location frontend
flutter run --dart-define=API_BASE_URL=http://127.0.0.1:8000/api
```

Jika perangkat terputus atau di-restart, periksa kembali daftar perangkat dan
atur ulang ADB Reverse.

Pada terminal lain, server dapat dijalankan pada komputer dengan:

```powershell
Set-Location api
php artisan serve --host 127.0.0.1 --port 8000
```

Pastikan `APP_URL` backend menggunakan origin yang sama dengan URL API Flutter
(tanpa `/api`), karena API mengembalikan URL route untuk file privat.

Android **debug manifest** mengizinkan HTTP untuk pengembangan lokal. Gunakan
HTTPS untuk deployment/release; jangan menerapkan konfigurasi HTTP debug sebagai
kebijakan server produksi.

## Menjalankan dan menguji Flutter

Jalankan analisis statis:

```powershell
Set-Location frontend
flutter analyze --no-pub
```

Jalankan seluruh test Flutter:

```powershell
flutter test --no-pub --concurrency=1
```

Untuk satu file test, berikan path file, misalnya:

```powershell
flutter test --no-pub --concurrency=1 test\profile_screen_test.dart
```

## Catatan cakupan

- Fitur student meliputi katalog, barang milik sendiri, pengajuan/negosiasi,
  transaksi, notifikasi, profil, dan percakapan melalui API.
- Role admin hanya memiliki UI pengelolaan kategori yang telah selesai.
- Realtime Laravel Reverb tersedia di repository, tetapi belum diaktifkan pada
  demonstrasi melalui perangkat Android. Pesan tetap dapat dimuat dan dikirim
  melalui API dari detail pengajuan.
- Pembayaran bersifat manual; aplikasi bukan payment gateway.
- Flutter tidak menyediakan fitur pelaporan pengguna, rating, rekomendasi
  berbasis rating, filter kategori katalog, atau pengelolaan status akun admin.
