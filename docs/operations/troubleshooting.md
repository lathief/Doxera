# Pemecahan masalah

Mulai dari status HTTP, `error.code`, dan `request_id`. Arti setiap kode ada di [referensi error](../reference/errors.md).

| Gejala | Pemeriksaan |
| --- | --- |
| API tidak start | `docker compose logs migrate init-storage api`. Konfigurasi invalid ditolak dengan pesan jelas, misalnya `APP_ENV` kosong atau secret JWT pendek |
| Readiness `503` | Database tidak bisa dihubungi dengan `DATABASE_URL`, atau versi skema berbeda dari binary. Jalankan migrasi |
| `checks.storage` gagal | Endpoint, bucket, dan key S3. Login dan approval tetap berjalan, upload dan unduhan gagal `503 STORAGE_UNAVAILABLE` |
| `make seed` menolak | Isi `SEED_ADMIN_PASSWORD` dan `SEED_DEMO_PASSWORD` (12+ karakter). Akun demo hanya untuk `APP_ENV=development` |
| `401` setelah idle atau logout | Refresh sekali. Bila sesi dicabut (logout, nonaktif, reset password, atau token lama dipakai ulang), login ulang |
| `429 LOGIN_RATE_LIMITED` | Tunggu hingga 15 menit. Bila semua user terkena, periksa `TRUSTED_PROXIES`, karena semua request mungkin terbaca dari IP proxy |
| `503 SERVICE_BUSY` saat login | Login serentak melebihi `AUTH_HASH_CONCURRENCY` |
| `404` pada resource yang ada | Departemen, ownership, assignment, dan visibilitas versi |
| `403` | Resource terlihat, tetapi permission tindakan kurang |
| `409 VERSION_CONFLICT` | Draft berubah sejak dibaca. Baca ulang detail |
| `413` | Ukuran file dan batas body reverse proxy, termasuk overhead multipart |
| `415` | Ekstensi dan isi file. DOCX juga dibatasi ukuran setelah dekompresi |
| `503 UPLOAD_COMMIT_UNKNOWN` | Ulangi dengan key dan isi yang sama |
| Metadata ada, file hilang | Cocokkan `object_key` dengan bucket dan backup, lalu pulihkan di lingkungan terpisah |
