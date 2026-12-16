# Pinjam[in]

Pinjam[in] adalah aplikasi Android untuk membantu mahasiswa menawarkan dan
menyewa barang dari mahasiswa lain. Aplikasi menyediakan alur dari katalog dan
pengajuan hingga pencatatan pembayaran manual, serah terima, serta pengembalian.

## Latar belakang dan tujuan

Mahasiswa terkadang membutuhkan barang untuk waktu terbatas tanpa harus
membelinya. Pinjam[in] menyediakan alur peminjaman yang terstruktur agar pemilik
dan peminjam dapat menemukan barang, berkomunikasi, menyepakati sewa, dan
mencatat proses transaksi melalui satu aplikasi.

## Pengguna dan role

- **Student**: mendaftar dan masuk, mencari barang, mengelola barang miliknya,
  mengajukan sewa, bernegosiasi, berkomunikasi melalui detail pengajuan, serta
  mengelola transaksi dan profilnya.
- **Admin**: mengelola kategori barang. Fitur admin lain tidak termasuk dalam
  versi demonstrasi ini.

## Fitur yang telah diimplementasikan

- Registrasi mahasiswa, login, dan pemuatan profil akun.
- Katalog barang dengan pencarian teks, detail barang, dan foto barang.
- Pengelolaan barang milik student, termasuk data barang dan fotonya.
- Pengajuan sewa, negosiasi harga/periode, dan pembatalan sesuai status.
- Riwayat dan pengiriman pesan percakapan melalui API dari detail pengajuan.
- Daftar dan detail transaksi, pencatatan pembayaran manual, unggah bukti,
  konfirmasi atau penolakan pembayaran, konfirmasi serah terima/pengembalian,
  serta pengajuan perpanjangan sewa.
- Notifikasi aktivitas dan proses terjadwal untuk menandai transaksi yang
  melewati waktu jatuh tempo.
- Pengelolaan kategori oleh admin.
- Foto profil privat yang hanya dapat dibaca dan dikelola oleh pemilik akun.

## Teknologi dan arsitektur

- **Aplikasi mobile**: Flutter dan Dart.
- **Backend**: Laravel REST API dan Laravel Sanctum untuk autentikasi token.
- **Database**: MySQL; struktur aplikasi dikelola melalui migration Laravel.
- **Realtime**: Laravel Reverb, event broadcasting, dan adapter Flutter tersedia
  di repository. Realtime belum diaktifkan pada demonstrasi perangkat; pesan
  tetap dapat dimuat dan dikirim melalui API.

Arsitektur utama:

```text
Aplikasi Flutter ── REST API / Sanctum ── Laravel ── MySQL
                                             └── Reverb (opsional; tidak aktif
                                                 pada demonstrasi perangkat)
```

## Struktur repository

```text
pinjamin/
├── api/       # Backend Laravel, route API, migration, dan test
├── frontend/  # Aplikasi Flutter untuk Android
├── database/  # Dokumentasi database, snapshot schema, dan ERD
└── README.md
```

Dokumentasi pendukung:

- [Panduan backend dan endpoint](api/README.md)
- [Panduan aplikasi Flutter](frontend/README.md)
- [Dokumentasi database](database/README.md)
- [ERD Mermaid](database/erd.md)
- [ERD gambar](database/erd.png)
- [Snapshot struktur database](database/schema.sql)

`reports` tercantum pada skema database, tetapi belum memiliki alur API atau UI
pelaporan. Keberadaan tabel tersebut tidak berarti fitur pelaporan tersedia.

## Instalasi dan menjalankan aplikasi

Siapkan MySQL, PHP/Composer, Flutter, dan Android SDK. Langkah rinci dan
persyaratan ada di README backend dan frontend.

1. Konfigurasikan backend lokal dan jalankan Laravel API:

   ```powershell
   Set-Location api
   composer install
   # Siapkan .env lokal dan database; lihat api/README.md
   # Hanya pada instalasi baru jika APP_KEY belum tersedia:
   php artisan key:generate
   php artisan migrate
   php artisan serve --host 0.0.0.0 --port 8000
   ```

2. Pada terminal lain, jalankan aplikasi di Android Emulator:

   ```powershell
   Set-Location frontend
   flutter pub get
   flutter run --dart-define=API_BASE_URL=http://10.0.2.2:8000/api
   ```

Untuk perangkat Android fisik, gunakan alamat LAN komputer atau ADB Reverse
sebagaimana dijelaskan di [frontend/README.md](frontend/README.md).

## Keterbatasan versi demonstrasi

- Pembayaran dicatat dan dikonfirmasi secara manual; tidak ada payment gateway.
- Realtime Reverb belum diaktifkan pada demonstrasi perangkat. Percakapan
  tersedia melalui API dan dibuka dari detail pengajuan.
- Fitur admin yang selesai hanya pengelolaan kategori. Pengelolaan status akun
  oleh admin belum tersedia.
- Belum tersedia pelaporan pengguna, rating, rekomendasi berbasis rating, atau
  filter kategori pada katalog.
- Tabel `reports` baru berupa struktur database, bukan fitur yang berjalan.
- Persyaratan admin untuk barang, akun, atau pelaporan tidak boleh disimpulkan
  dari adanya kolom/tabel saja.

## Status final project UAS

Pengembangan fitur aplikasi telah dihentikan dan aplikasi telah
didemonstrasikan melalui perangkat Android. Repository ini mendokumentasikan
cakupan implementasi dan keterbatasan versi demonstrasi; README ini tidak
menambahkan klaim bahwa fitur yang belum tersedia telah selesai.
