# Database Pinjam[in]

Pinjam[in] menggunakan MySQL 8.4.3 dengan InnoDB dan utf8mb4. Struktur database dikelola melalui migration Laravel pada `api/database/migrations/`.

## Isi folder

| File | Keterangan |
|---|---|
| `schema.sql` | Snapshot struktur MySQL aktual (23 tabel), diekspor tanpa isi data. |
| [erd.png](erd.png) | ERD ringkas 13 entitas operasional untuk presentasi dan artikel; menampilkan atribut pilihan dan relasi utama. |
| [erd.md](erd.md) | ERD Mermaid lengkap 14 entitas domain, semua kolom dan 33 constraint foreign key, termasuk tabel laporan yang belum menjadi fitur aktif. |

## Entitas domain

| Tabel | Fungsi |
|---|---|
| `users` | Akun, role pengguna dan status akun. |
| `student_profiles` | Identitas mahasiswa dan referensi foto profil. |
| `categories` | Kategori barang dan status aktif kategori. |
| `items` | Informasi, pemilik, harga harian dan kondisi barang. |
| `item_images` | Referensi foto barang dan penanda foto utama. |
| `rental_requests` | Pengajuan penyewaan oleh peminjam. |
| `rental_negotiations` | Riwayat penawaran harga dan periode penyewaan. |
| `rental_transactions` | Kesepakatan penyewaan, waktu sewa, serah terima, keterlambatan dan pengembalian. |
| `rental_extensions` | Riwayat pengajuan perpanjangan sewa. |
| `payments` | Pencatatan dan verifikasi pembayaran manual (sewa dan perpanjangan). |
| `conversations` | Percakapan yang terkait dengan pengajuan penyewaan. |
| `messages` | Pesan dalam percakapan. |
| `notifications` | Notifikasi aktivitas pengguna. |
| `reports` | Struktur rancangan laporan; fitur pelaporan belum diimplementasikan pada versi demo. |

Tabel pendukung Laravel (9): `cache`, `cache_locks`, `failed_jobs`, `job_batches`, `jobs`, `migrations`, `password_reset_tokens`, `personal_access_tokens`, dan `sessions`.

## Menyiapkan database lokal

1. Jalankan MySQL.
2. Buat database kosong bernama `pinjamin_db` (atau nama lain yang dipilih untuk pengembangan).
3. Dari folder `api/`, siapkan dependensi PHP dengan `composer install`, salin `.env.example` menjadi `.env` bila belum ada, dan sesuaikan konfigurasi DB_CONNECTION, DB_HOST, DB_PORT, DB_DATABASE, DB_USERNAME dan DB_PASSWORD dengan lingkungan lokal. Jangan memasukkan kredensial ke Git.
4. Jalankan `php artisan key:generate` bila ini instalasi baru dan APP_KEY belum tersedia.
5. Jalankan:

   ```powershell
   php artisan migrate
   php artisan migrate:status
   ```

   Pada instalasi yang sudah digunakan, periksa target database terlebih dahulu sebelum menjalankan migration.

**Penting:** migration merupakan cara utama menyiapkan database. Jangan mengimpor `schema.sql` lalu menjalankan migration dari awal pada database yang sama, karena snapshot SQL tidak berisi riwayat migration dan tabel dapat sudah terbentuk. Snapshot dipakai untuk dokumentasi struktur atau pemeriksaan pada database kosong yang terpisah, bukan untuk menimpa database demo.

## Ekspor schema

Contoh perintah untuk lingkungan MySQL lokal (masukkan konfigurasi akun yang sesuai; hindari password pada command line):

```powershell
mysqldump --host=127.0.0.1 --port=3306 --user=root --no-data --no-tablespaces --skip-lock-tables --skip-add-drop-table --set-gtid-purged=OFF --result-file=database/schema.sql pinjamin_db
```

Jalankan dari root repository. Ekspor schema tidak memuat baris data mahasiswa, pesan, pembayaran, maupun transaksi. Snapshot struktur dapat memuat nilai AUTO_INCREMENT pada saat ekspor dan definisi default tabel.

## Catatan ruang lingkup

Skema menunjukkan relasi dan nilai status yang diizinkan oleh database. Otorisasi, validasi, transisi status dan aturan bisnis lain dijalankan oleh backend Laravel. Adanya kolom atau tabel bukan berarti setiap kemungkinan fitur telah tersedia pada UI atau API.
