# Deployment dan pemulihan

> Status: rencana. Belum ada Compose, image, atau migrasi di workspace ini. Panduan berikut adalah target v1.0 dan diverifikasi saat implementasi tersedia.

## Menjalankan layanan

- Jalankan API, PostgreSQL, dan MinIO dengan volume persisten untuk kedua penyimpanan. Untuk demo lokal, ikuti [instalasi](../getting-started/installation.md).
- Provision login runtime PostgreSQL `doxera_api` dengan `CONNECT` pada database dan `USAGE` pada skema `public`, lalu terapkan migrasi memakai akun pemilik skema. Jalankan API dengan login runtime dan provision bucket privat. Di luar Compose, pisahkan `DATABASE_URL` dan `MIGRATION_DATABASE_URL`. Verifikasi koneksi dengan kedua service account API.
- Berikan akses jaringan ke API melalui reverse proxy TLS. Akses PostgreSQL, MinIO, dan console mengikuti kebijakan jaringan internal. Salurkan secret melalui mekanisme environment deployment.
- Selaraskan hard limit body pada proxy dengan `MAX_UPLOAD_REQUEST_BYTES`. `MAX_UPLOAD_BYTES` membatasi file. Sediakan ruang staging untuk `MAX_CONCURRENT_UPLOADS` per instance. Timeout HTTP bersifat global (`HTTP_READ_TIMEOUT=60s`, `HTTP_WRITE_TIMEOUT=300s`, tanpa timeout per route). Batas tulis 300 detik membatasi lama satu unduhan streaming, jadi naikkan bila file atau jaringan lebih lambat.
- Throttle login, slot upload, dan staging dihitung per instance. Dengan lebih dari satu instance, batas efektifnya dikali jumlah instance.
- Pantau ukuran tabel `audit_logs` dan `upload_receipts`. Keduanya hanya bertambah pada v1.0. Receipt tidak boleh dipurge dan akun API tidak boleh menghapus audit, jadi retention dan partisi dikerjakan manual oleh operator sampai [M07](../post-mvp.md).
- Upstream MinIO tidak lagi dipelihara dan hanya mendistribusikan source. Bangun server dari tag source yang dipin dan jadwalkan peninjauan. Akses storage lewat SDK S3 agar backend S3-compatible lain dapat menggantikannya (lihat ADR-003 di [catatan keputusan](../ai/decisions.md)).
- Pada Compose, jalankan `init-db-role` sebelum migrasi. Tunggu `migrate` dan `init-bucket` sukses sebelum menyalakan API. Arahkan health probe ke `/health/live` dan readiness probe ke `/health/ready`. Saat SIGTERM, API menurunkan readiness ke `503` lalu menunggu request in-flight sampai `HTTP_SHUTDOWN_TIMEOUT`. Beri jeda terminasi orchestrator sedikit lebih panjang dari nilai itu.
- Jalankan image API sebagai user non-root dengan filesystem root read-only dan `tmpfs` untuk direktori staging. Ukuran `tmpfs` minimal `MAX_CONCURRENT_UPLOADS` kali `MAX_UPLOAD_BYTES`.

## Keamanan operasional

- Ambil kredensial dari pengelola secret atau deployment secret, bukan dari `.env` yang di-commit. Rotasi `JWT_ACCESS_SECRET` membuat semua access token lama tidak valid.
- Gunakan identitas database dan storage dengan hak minimum. Akun API hanya boleh `INSERT` dan `SELECT` pada `audit_logs`.
- Gunakan HTTPS. Isi `TRUSTED_PROXIES` hanya dengan alamat reverse proxy Anda, karena nilai itu menentukan IP yang dipakai throttle login dan audit. Batasi CORS dengan allowlist.
- Batasi akses Swagger UI dan `/metrics` ke jaringan internal.
- Baseline v1.0 memvalidasi tipe dan konten file, tetapi belum memindai antivirus. Gunakan file sintetis untuk demo dan fixture.
- Perlakukan log, audit, dan backup database serta object storage sebagai data internal. Token, password, isi file, dan metadata sensitif tidak boleh masuk log.

Kontrol yang direncanakan dan risikonya ada di [threat model](../../SYSTEM_DESIGN.md#16-security-threats-dan-mitigations). Lihat [pelaporan keamanan](../../SECURITY.md) untuk kanal pelaporan.

## Pembaruan versi

1. Cocokkan rilis, versi skema, dan prosedur migrasi. Lakukan backup PostgreSQL dan MinIO pada titik konsisten.
2. Uji migrasi, readiness, dan flow upload → approval → download pada staging dengan data sintetis.
3. Terapkan perubahan sesuai kompatibilitas skema. Siapkan rollback aplikasi atau pemulihan backup yang telah diuji.
4. Periksa kesiapan dependensi dan lakukan smoke test sebelum mengembalikan trafik.

## Backup dan restore

Backup PostgreSQL serta object MinIO. Catat waktu atau titik pemulihan keduanya. Untuk backup sederhana, hentikan sementara operasi tulis atau gunakan mekanisme backup yang menyediakan titik pemulihan yang selaras.

Uji restore pada instalasi terisolasi. Periksa referensi database yang kehilangan object, object yang belum direferensikan, dan checksum pada sampel file. Jalankan pemeriksaan pengunduhan published version dan audit. Reconciliation M03 melaporkan kandidat secara read-only. Untuk `UPLOAD_COMMIT_UNKNOWN`, periksa PostgreSQL primary dengan upload receipt, `version_id`, `object_key`, dan korelasi request. Jangan purge berdasarkan umur atau satu hasil lookup kosong. Prosedur operasi harus memastikan upload/commit selesai dan tidak ada referensi sebelum menghapus object. Soft delete menjaga riwayat dan belum menetapkan kebijakan purge.

Rujuk [konfigurasi](../reference/configuration.md), [konsistensi penyimpanan](../reference/database.md), dan [keamanan operasional](#keamanan-operasional).
