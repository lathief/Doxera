# Changelog

## Unreleased

### Model metadata per versi, fondasi M01, dan hardening

- Memindahkan judul, deskripsi, kategori, metadata `jsonb`, dan `draft_revision` ke `document_versions` (ADR-008). Menghapus `document_metadata` dan `review_snapshot`. Query pencarian tidak lagi bercabang per status, dan filter metadata memakai indeks GIN dengan exact-match. DDL dan query diuji pada PostgreSQL 18.
- Memindahkan request ID, graceful shutdown, CI, dan `api/openapi.yaml` (kontrak HTTP utama) ke M01. `/metrics` ke M03. Integration test memakai `testcontainers-go`.
- Menambahkan hardening login (respons identik dan hash tiruan, semaphore hashing, JWT HS256 saja), `TRUSTED_PROXIES`, `HTTP_READ_HEADER_TIMEOUT`, batas dekompresi DOCX, container non-root, dan cache readiness.
- Menyederhanakan dokumen: paket kerja digabung ke roadmap, keamanan operasional digabung ke deployment, contoh kode Go diganti tabel kontrak port, dan riwayat worklog yang tidak dapat diverifikasi diringkas.

### Penyederhanaan dan baseline v1.0

- Menyelaraskan status dokumen dengan workspace (tahap rancangan, tanpa kode). Menambahkan `CONTRIBUTING.md` dan `.env.example`, serta mengisi `SECURITY.md`.
- Menambahkan `POST /users/:id/password-reset`, permission `documents.download` dan `users.read` beserta tabel seed role, throttle login (`429 LOGIN_RATE_LIMITED`), dan pengecekan sesi `sid` agar logout langsung efektif (ADR-007).
- Menetapkan visibilitas approval (`404` untuk pihak tak berhak), upload revisi saat current `DRAFT`, scope idempotensi `document:<uuid>` dengan kolom `varchar(64)`, FK pointer versi `DEFERRABLE INITIALLY DEFERRED`, serta indeks tambahan dan pagination audit.
- Menetapkan Argon2id saja, menghapus `422`, membatasi kedalaman folder 5, dan menaikkan timeout HTTP menjadi read 60s dan write 300s.
- Mengeluarkan arsip, `GET /roles`, pemindahan folder, dan `POST /me/password` dari v1.0 ke [backlog](docs/post-mvp.md). Menghapus `archived_at` dari skema.
- Menyusun ulang roadmap menjadi jalur tipis (M01 hanya auth, upload, approval, unduhan, audit). Menambahkan seed dua approver per departemen demo dan risiko MinIO tidak dipelihara pada ADR-003.

### Tindak lanjut review desain

- Memisahkan login PostgreSQL API dari bootstrap/migrator dan menambahkan migrasi grant baca departemen untuk akun runtime.
- Menetapkan snapshot approval, proyeksi current/published, akses riwayat per versi, dan pencabutan sesi pada nonaktif/reset sebagai kontrak implementasi.
- Menetapkan pengukuran query plan sebelum penambahan indeks lanjutan.

- Menetapkan review independen dan `draft_revision` untuk menolak submit dari metadata stale pada versi file yang sama.

- Mewajibkan commit audit sebelum mengunduh file dan menolak PATCH metadata dengan pasangan versi/revision stale.

### Catatan koreksi bootstrap M01

- Entri sebelumnya tentang runtime Go/Gin, Compose, migrasi, dan init bucket dicabut dari status aktif. Artefak itu tidak ada di workspace ini. Status yang berlaku adalah tahap rancangan tanpa kode.

### Dokumentasi

- Menambahkan README, roadmap, panduan kontribusi dan implementasi, serta indeks dokumentasi Doxera.
- Mendokumentasikan rancangan API v1.0, pengelolaan dokumen, approval, pencarian, operasional, dan verifikasi.
- Menambahkan template konfigurasi lokal serta koleksi dan environment Postman untuk kontrak rancangan.

### Penegasan kontrak Doxera

- Membedakan rollback dan hasil commit tak pasti agar kompensasi tidak menghapus object yang mungkin sudah direferensikan.
- Menyeragamkan proyeksi versi berizin untuk respons, filter, dan total. Status akun, departemen, serta izin dibaca ulang dari PostgreSQL pada request yang dilindungi.
- Menetapkan `version_id` pada submit approval, guard delete saat pending, lock bersama untuk delete/insert isi folder, serta composite FK untuk scope departemen.
- Menyelaraskan Quickstart, contoh Postman, roadmap, dan tes penerimaan untuk perubahan kontrak tersebut.

### Bootstrap dan alur upload

- Menetapkan startup Compose dengan migrasi PostgreSQL dan init bucket MinIO sebelum API.
- Menyertakan PDF sintetis v1–v3, receipt idempotensi upload, sequence kode dokumen, serta direktori approver satu departemen.
- Menyelaraskan Quickstart, Postman, dan matriks verifikasi dengan kontrak baru.

### Health probe dan batas I/O

- Menempatkan liveness dan readiness dasar pada M01 sebelum seed. M03 memperluas skenario outage dan graceful shutdown.
- Menetapkan pembacaan awal stream sebelum audit download dan respons file.
- Memisahkan batas file, request multipart, dan slot staging aktif serta menambahkan kriteria cleanup saat pembatalan.

### Sesi dan approval

- Menetapkan `sid` stabil per login serta lock yang sama untuk refresh dan logout.
- Menambahkan pembatalan approval berizin dan audit. Draft dapat diajukan kembali ketika approver tidak tersedia.
- Menyelaraskan Postman dan skenario uji untuk kedua jalur konkurensi.

### Audit M01 dan status akses

- Menjadwalkan audit transaksional untuk mutasi folder dan dokumen sejak M01, dengan rollback atomik metadata, receipt, dan audit.
- Menetapkan hasil `404` untuk resource yang tidak terlihat, `403` untuk tindakan terlarang pada resource yang terlihat, dan `409 DOCUMENT_NOT_PUBLISHED` untuk unduhan default yang berizin tanpa versi published.

Status awal tercatat di [worklog](docs/ai/worklog.md).
