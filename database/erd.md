# ERD Pinjam[in] — struktur database aktual

Diagram berikut memuat 14 tabel domain pada snapshot MySQL yang diekspor 16 Desember 2026. Tabel `reports` merupakan struktur rancangan; fitur pelaporan belum diimplementasikan pada versi demo. Tabel internal Laravel tidak ditampilkan.

Diagram menggambarkan kardinalitas yang ditentukan oleh constraint SQL, bukan seluruh aturan bisnis di aplikasi.

```mermaid
erDiagram
    users ||--o| student_profiles : "user_id"
    users |o--o{ student_profiles : "verified_by"
    categories ||--o{ items : "category_id"
    users ||--o{ items : "owner_id"
    items ||--o{ item_images : "item_id"
    users ||--o{ rental_requests : "borrower_id"
    items ||--o{ rental_requests : "item_id"
    users ||--o{ rental_negotiations : "proposer_id"
    rental_requests ||--o{ rental_negotiations : "request_id"
    users |o--o{ rental_negotiations : "responded_by"
    rental_negotiations ||--o| rental_transactions : "accepted_negotiation_id, request_id"
    users ||--o{ rental_transactions : "borrower_id"
    items ||--o{ rental_transactions : "item_id"
    users ||--o{ rental_transactions : "owner_id"
    rental_requests ||--o| rental_transactions : "request_id"
    rental_extensions |o--o{ rental_extensions : "previous_extension_id"
    users ||--o{ rental_extensions : "proposer_id"
    users |o--o{ rental_extensions : "responded_by"
    rental_transactions ||--o{ rental_extensions : "transaction_id"
    users |o--o{ payments : "confirmed_by"
    rental_extensions |o--o{ payments : "extension_id, transaction_id"
    users |o--o{ payments : "rejected_by"
    users ||--o{ payments : "reported_by"
    rental_transactions ||--o{ payments : "transaction_id"
    rental_requests ||--o| conversations : "request_id"
    conversations ||--o{ messages : "conversation_id"
    users ||--o{ messages : "sender_id"
    users ||--o{ notifications : "user_id"
    items |o--o{ reports : "item_id"
    users |o--o{ reports : "reported_user_id"
    users ||--o{ reports : "reporter_id"
    users |o--o{ reports : "reviewed_by"
    rental_transactions |o--o{ reports : "transaction_id"
    users {
        bigint id PK
        varchar name
        varchar email
        timestamp email_verified_at
        varchar password
        enum role
        enum account_status
        varchar remember_token
        timestamp created_at
        timestamp updated_at
    }
    student_profiles {
        bigint user_id PK, FK
        varchar nim
        varchar university_name
        varchar study_program
        varchar whatsapp_number
        varchar profile_photo_path
        enum verification_status
        enum verification_method
        timestamp verified_at
        bigint verified_by FK
        timestamp created_at
        timestamp updated_at
    }
    categories {
        bigint id PK
        varchar name
        text description
        tinyint is_active
        timestamp created_at
        timestamp updated_at
    }
    items {
        bigint id PK
        bigint owner_id FK
        bigint category_id FK
        varchar title
        text description
        decimal daily_price
        enum item_condition
        text condition_notes
        enum listing_status
        timestamp created_at
        timestamp updated_at
        timestamp deleted_at
    }
    item_images {
        bigint id PK
        bigint item_id FK
        varchar image_path
        tinyint is_primary
        smallint sort_order
        timestamp created_at
        timestamp updated_at
    }
    rental_requests {
        bigint id PK
        bigint item_id FK
        bigint borrower_id FK
        text request_message
        enum status
        timestamp cancelled_at
        timestamp created_at
        timestamp updated_at
    }
    rental_negotiations {
        bigint id PK
        bigint request_id FK
        bigint proposer_id FK
        decimal proposed_daily_price
        datetime proposed_start_at
        datetime proposed_due_at
        text message
        enum status
        bigint responded_by FK
        timestamp responded_at
        timestamp created_at
        timestamp updated_at
    }
    rental_transactions {
        bigint id PK
        bigint request_id FK
        bigint accepted_negotiation_id FK
        bigint item_id FK
        bigint owner_id FK
        bigint borrower_id FK
        decimal agreed_daily_price
        decimal total_price
        datetime start_at
        datetime due_at
        timestamp overdue_at
        timestamp owner_handover_confirmed_at
        timestamp borrower_received_confirmed_at
        timestamp borrower_returned_at
        timestamp owner_return_received_at
        enum status
        text cancellation_reason
        timestamp completed_at
        timestamp created_at
        timestamp updated_at
    }
    rental_extensions {
        bigint id PK
        bigint transaction_id FK
        bigint proposer_id FK
        bigint previous_extension_id FK
        datetime previous_due_at
        datetime proposed_due_at
        decimal proposed_fee
        text message
        enum status
        bigint responded_by FK
        timestamp responded_at
        timestamp created_at
        timestamp updated_at
    }
    payments {
        bigint id PK
        bigint transaction_id FK
        bigint extension_id FK
        bigint reported_by FK
        enum payment_method
        enum payment_type
        decimal amount
        varchar proof_path
        text payment_note
        enum payment_status
        timestamp reported_at
        bigint confirmed_by FK
        timestamp confirmed_at
        bigint rejected_by FK
        timestamp rejected_at
        text rejection_note
        timestamp created_at
        timestamp updated_at
    }
    conversations {
        bigint id PK
        bigint request_id FK
        enum status
        timestamp last_message_at
        timestamp created_at
        timestamp updated_at
    }
    messages {
        bigint id PK
        bigint conversation_id FK
        bigint sender_id FK
        text content
        timestamp read_at
        timestamp created_at
        timestamp updated_at
    }
    notifications {
        bigint id PK
        bigint user_id FK
        varchar type
        varchar title
        text body
        json data
        timestamp read_at
        timestamp created_at
    }
    reports {
        bigint id PK
        bigint reporter_id FK
        bigint reported_user_id FK
        bigint transaction_id FK
        bigint item_id FK
        varchar reason
        text description
        varchar evidence_path
        enum status
        bigint reviewed_by FK
        text admin_note
        timestamp reviewed_at
        timestamp created_at
        timestamp updated_at
    }
```

## Relasi foreign key

| Tabel anak | Kolom FK | Tabel induk | Kolom rujukan | Induk per anak | Anak per induk |
|---|---|---|---|---|---|
| `student_profiles` | `user_id` | `users` | `id` | 1 | 0..1 |
| `student_profiles` | `verified_by` | `users` | `id` | 0..1 | 0..n |
| `items` | `category_id` | `categories` | `id` | 1 | 0..n |
| `items` | `owner_id` | `users` | `id` | 1 | 0..n |
| `item_images` | `item_id` | `items` | `id` | 1 | 0..n |
| `rental_requests` | `borrower_id` | `users` | `id` | 1 | 0..n |
| `rental_requests` | `item_id` | `items` | `id` | 1 | 0..n |
| `rental_negotiations` | `proposer_id` | `users` | `id` | 1 | 0..n |
| `rental_negotiations` | `request_id` | `rental_requests` | `id` | 1 | 0..n |
| `rental_negotiations` | `responded_by` | `users` | `id` | 0..1 | 0..n |
| `rental_transactions` | `accepted_negotiation_id, request_id` | `rental_negotiations` | `id, request_id` | 1 | 0..1 |
| `rental_transactions` | `borrower_id` | `users` | `id` | 1 | 0..n |
| `rental_transactions` | `item_id` | `items` | `id` | 1 | 0..n |
| `rental_transactions` | `owner_id` | `users` | `id` | 1 | 0..n |
| `rental_transactions` | `request_id` | `rental_requests` | `id` | 1 | 0..1 |
| `rental_extensions` | `previous_extension_id` | `rental_extensions` | `id` | 0..1 | 0..n |
| `rental_extensions` | `proposer_id` | `users` | `id` | 1 | 0..n |
| `rental_extensions` | `responded_by` | `users` | `id` | 0..1 | 0..n |
| `rental_extensions` | `transaction_id` | `rental_transactions` | `id` | 1 | 0..n |
| `payments` | `confirmed_by` | `users` | `id` | 0..1 | 0..n |
| `payments` | `extension_id, transaction_id` | `rental_extensions` | `id, transaction_id` | 0..1 | 0..n |
| `payments` | `rejected_by` | `users` | `id` | 0..1 | 0..n |
| `payments` | `reported_by` | `users` | `id` | 1 | 0..n |
| `payments` | `transaction_id` | `rental_transactions` | `id` | 1 | 0..n |
| `conversations` | `request_id` | `rental_requests` | `id` | 1 | 0..1 |
| `messages` | `conversation_id` | `conversations` | `id` | 1 | 0..n |
| `messages` | `sender_id` | `users` | `id` | 1 | 0..n |
| `notifications` | `user_id` | `users` | `id` | 1 | 0..n |
| `reports` | `item_id` | `items` | `id` | 0..1 | 0..n |
| `reports` | `reported_user_id` | `users` | `id` | 0..1 | 0..n |
| `reports` | `reporter_id` | `users` | `id` | 1 | 0..n |
| `reports` | `reviewed_by` | `users` | `id` | 0..1 | 0..n |
| `reports` | `transaction_id` | `rental_transactions` | `id` | 0..1 | 0..n |

**Catatan:**

- Foreign key komposit `rental_transactions(accepted_negotiation_id, request_id)` memastikan negosiasi terpilih berasal dari pengajuan yang sama.
- Foreign key komposit `payments(extension_id, transaction_id)` memastikan perpanjangan yang dirujuk terkait dengan transaksi yang sama ketika `extension_id` tidak null.
- `student_profiles.user_id` adalah PK sekaligus FK; satu pengguna memiliki maksimal satu profil mahasiswa.
- `reports` memiliki target opsional berupa pengguna, transaksi atau barang, dengan CHECK minimal satu target harus terisi. Ini bukan bukti alur pelaporan telah diimplementasikan.
- `schema.sql` adalah sumber tipe, nullability, default, indeks, constraint dan detail lengkap lainnya.
