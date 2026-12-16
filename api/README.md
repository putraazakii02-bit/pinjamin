# Backend Pinjam[in]

Backend ini menyediakan REST API Laravel untuk aplikasi Flutter Pinjam[in].
Daftar endpoint berikut disusun dari `routes/api.php`. Prefix `/api` ditambahkan
oleh konfigurasi routing Laravel.

## Persyaratan sistem

- PHP **8.3 atau lebih baru** dan ekstensi yang dibutuhkan Laravel serta paket
  Composer.
- Composer.
- MySQL **8.4.3** (InnoDB, `utf8mb4`), sesuai dokumentasi database repository.
- Terminal dengan akses ke jaringan tempat API akan dijalankan.

Versi Laravel dan paket backend yang tercantum pada `composer.json` adalah
Laravel 13, Sanctum 4, dan Reverb 1.15.

## Instalasi dependency

Dari direktori repository:

```powershell
Set-Location api
composer install
```

## Konfigurasi `.env`

Salin `.env.example` menjadi `.env` jika file lokal belum tersedia. Atur nilai
sesuai lingkungan sendiri. Contoh berikut hanya template; ganti seluruh
placeholder secara lokal dan jangan menyimpan kredensial ke Git:

```dotenv
APP_NAME="Pinjam[in]"
APP_ENV=local
APP_KEY=
APP_DEBUG=true
APP_URL=http://<HOST_API>:8000

DB_CONNECTION=mysql
DB_HOST=127.0.0.1
DB_PORT=3306
DB_DATABASE=<NAMA_DATABASE_LOKAL>
DB_USERNAME=<USERNAME_MYSQL>
DB_PASSWORD=<PASSWORD_MYSQL>
```

Pada instalasi baru, jika `APP_KEY` belum tersedia, buat dengan perintah:

```powershell
php artisan key:generate
```

Jangan jalankan perintah ini pada instalasi yang sudah memiliki `APP_KEY`
karena akan mengganti key yang ada.

Nilai `DB_CONNECTION` pada `.env.example` menggunakan SQLite sebagai default
template. Untuk konfigurasi proyek ini gunakan MySQL seperti contoh di atas.
Jangan menyalin kredensial dari mesin demonstrasi ke dokumentasi. Ganti
`<HOST_API>` dengan host yang sama seperti origin pada `API_BASE_URL` Flutter,
tanpa akhiran `/api`. Contohnya `10.0.2.2` untuk emulator Android, alamat LAN
komputer untuk Wi-Fi, atau `127.0.0.1` untuk ADB Reverse. URL file terlindungi
dibentuk API berdasarkan `APP_URL`, sehingga origin keduanya perlu cocok.

## Database dan migration

1. Jalankan MySQL dan buat database lokal kosong, misalnya `pinjamin_db`, dengan
   charset `utf8mb4`.
2. Pastikan konfigurasi `DB_*` di `.env` mengarah ke database tersebut.
3. Jalankan migration dan periksa statusnya:

   ```powershell
   php artisan migrate
   php artisan migrate:status
   ```

Migration merupakan sumber struktur database yang dapat dijalankan ulang pada
database baru. Lihat [dokumentasi database](../database/README.md),
[ERD](../database/erd.md), dan [snapshot schema](../database/schema.sql).
Snapshot SQL adalah dokumentasi struktur; jangan mengimpor snapshot ke database
yang sama sebelum menjalankan migration. Migration menyiapkan struktur tabel,
tetapi tidak otomatis menjamin akun admin atau kategori awal tersedia. Jangan
mengasumsikan data tersebut ada setelah migration berhasil.

## Autentikasi dan otorisasi

- Registrasi membuat akun dengan role `student`; login mengembalikan token
  Laravel Sanctum.
- Kirim token pada endpoint terlindungi dengan header
  `Authorization: Bearer <TOKEN>`.
- Sebagian besar endpoint yang memerlukan sesi memakai middleware
  `auth:sanctum` dan `active.account`.
- Route admin kategori juga memakai middleware `admin`.
- `POST /api/auth/logout` memerlukan autentikasi Sanctum. Profil akun melalui
  `GET /api/user` juga memerlukan akun aktif.
- Foto profil memiliki route baca/tulis/hapus tersendiri. Route memakai akun
  yang sedang terautentikasi; file disimpan privat dan path internal tidak
  dikirim sebagai URL publik.

Jangan mencantumkan token atau kredensial pada dokumentasi, tangkapan layar, atau
repository.

## Menjalankan API

```powershell
Set-Location api
php artisan serve --host 0.0.0.0 --port 8000
```

Host `0.0.0.0` memungkinkan emulator/perangkat pada jaringan yang sesuai
mengakses server. Atur firewall dan URL API Flutter secara lokal; lihat
[panduan koneksi frontend](../frontend/README.md).

## Scheduler deteksi transaksi overdue

`routes/console.php` menjadwalkan perintah
`rental-transactions:mark-overdue` setiap menit. Perintah memeriksa transaksi
aktif yang melewati `due_at`, memperbarui status menjadi overdue, dan membuat
notifikasi untuk pihak transaksi.

Untuk menjalankan scheduler selama pengembangan, buka terminal terpisah:

```powershell
Set-Location api
php artisan schedule:work
```

Scheduler hanya berjalan selama proses tersebut aktif. Pada server produksi,
konfigurasikan Laravel Scheduler sesuai dokumentasi deployment.

## Daftar endpoint

### Endpoint publik dan autentikasi

| Method | Endpoint | Keterangan |
|---|---|---|
| `GET` | `/api/categories` | Daftar kategori publik. |
| `GET` | `/api/categories/{category}` | Detail kategori publik. |
| `POST` | `/api/auth/register` | Registrasi student; dibatasi throttle. |
| `POST` | `/api/auth/login` | Login; dibatasi throttle. |
| `POST` | `/api/auth/logout` | Logout token Sanctum; autentikasi diperlukan. |
| `GET` | `/api/user` | Profil pengguna; autentikasi dan akun aktif diperlukan. |

### Admin

Semua endpoint berikut memerlukan `auth:sanctum`, akun aktif, dan role `admin`.

| Method | Endpoint | Keterangan |
|---|---|---|
| `GET` | `/api/admin/categories` | Daftar kategori admin. |
| `POST` | `/api/admin/categories` | Membuat kategori. |
| `PATCH` | `/api/admin/categories/{category}` | Memperbarui kategori. |
| `PATCH` | `/api/admin/categories/{category}/status` | Memperbarui status kategori. |

### Endpoint dengan autentikasi dan akun aktif

| Method | Endpoint |
|---|---|
| `GET`, `POST`, `DELETE` | `/api/user/profile/photo` |
| `GET` | `/api/notifications` |
| `PATCH` | `/api/notifications/{notification}/read` |
| `GET` | `/api/items` |
| `GET` | `/api/my/items` |
| `POST` | `/api/items` |
| `GET`, `PATCH`, `DELETE` | `/api/items/{item}` |
| `POST` | `/api/items/{item}/images` |
| `DELETE` | `/api/items/{item}/images/{image}` |
| `PATCH` | `/api/items/{item}/images/{image}/primary` |
| `GET` | `/api/items/{item}/images/{image}/file` |
| `POST` | `/api/items/{item}/rental-requests` |
| `GET` | `/api/my/rental-requests` |
| `GET` | `/api/incoming/rental-requests` |
| `GET` | `/api/rental-requests/{rentalRequest}` |
| `PATCH` | `/api/rental-requests/{rentalRequest}/cancel` |
| `GET`, `POST` | `/api/rental-requests/{rentalRequest}/conversation/messages` |
| `PATCH` | `/api/rental-requests/{rentalRequest}/negotiations/{negotiation}/accept` |
| `PATCH` | `/api/rental-requests/{rentalRequest}/negotiations/{negotiation}/counter` |
| `PATCH` | `/api/rental-requests/{rentalRequest}/negotiations/{negotiation}/reject` |
| `GET` | `/api/my/rental-transactions` |
| `GET` | `/api/incoming/rental-transactions` |
| `GET` | `/api/rental-transactions/{transaction}` |
| `POST`, `GET` | `/api/rental-transactions/{transaction}/extensions` |
| `PATCH` | `/api/rental-transactions/{transaction}/extensions/{extension}/accept` |
| `PATCH` | `/api/rental-transactions/{transaction}/extensions/{extension}/reject` |
| `PATCH` | `/api/rental-transactions/{transaction}/extensions/{extension}/withdraw` |
| `POST` | `/api/rental-transactions/{transaction}/extensions/{extension}/payments` |
| `PATCH` | `/api/rental-transactions/{transaction}/extensions/{extension}/payments/{payment}/confirm` |
| `PATCH` | `/api/rental-transactions/{transaction}/extensions/{extension}/payments/{payment}/reject` |
| `GET`, `POST` | `/api/rental-transactions/{transaction}/payments` |
| `PATCH` | `/api/rental-transactions/{transaction}/payments/{payment}/confirm` |
| `PATCH` | `/api/rental-transactions/{transaction}/payments/{payment}/reject` |
| `GET` | `/api/rental-transactions/{transaction}/payments/{payment}/proof` |
| `PATCH` | `/api/rental-transactions/{transaction}/handover/owner-confirm` |
| `PATCH` | `/api/rental-transactions/{transaction}/handover/borrower-confirm` |
| `PATCH` | `/api/rental-transactions/{transaction}/return/borrower-confirm` |
| `PATCH` | `/api/rental-transactions/{transaction}/return/owner-confirm` |

Daftar tersebut mencerminkan route yang didaftarkan pada `routes/api.php`.
Belum ada endpoint pelaporan pengguna, rating/rekomendasi, pengelolaan barang
oleh admin, atau pengelolaan status akun oleh admin. Tabel `reports` pada
database belum merupakan fitur API.

## Percakapan dan Reverb

Riwayat dan pengiriman pesan percakapan tersedia melalui endpoint
`conversation/messages` di atas. Percakapan diakses dari detail pengajuan.
Laravel Reverb, channel terautentikasi, event pesan, dan adapter Flutter tersedia
di kode, tetapi koneksi realtime belum diaktifkan pada demonstrasi perangkat.
Jangan menganggap status realtime aktif hanya karena paket dan konfigurasi
infrastrukturnya ada.

## Automated testing

Test backend menggunakan PHPUnit/Laravel:

```powershell
Set-Location api
php artisan test
```

`phpunit.xml` mengarahkan test ke koneksi MySQL dan database `pinjamin_test`.
Siapkan database uji terpisah, atur kredensial lokal melalui konfigurasi
testing, dan pastikan migration tersedia sebelum menjalankan test. Jangan
menggunakan database demonstrasi atau memasukkan kredensial ke Git.
