# Deployment dan pemulihan

Desain Compose ada di [SYSTEM_DESIGN §17.1](../../SYSTEM_DESIGN.md#171-docker-compose-lokal) dan konfigurasi di [referensi konfigurasi](../reference/configuration.md).

## Menjalankan layanan

- PostgreSQL 18 dan object storage memakai volume persisten.
- Job `migrate` memakai akun pemilik skema dan membuat role runtime `doxera_api`. API hanya menerima `DATABASE_URL` milik `doxera_api` dan key S3 yang dibatasi ke satu bucket.
- Paparkan API lewat reverse proxy TLS. Batas body proxy disamakan dengan `MAX_UPLOAD_REQUEST_BYTES`. PostgreSQL, storage, `/metrics`, dan Swagger hanya dari jaringan internal.
- Container API: user non-root, filesystem root read-only, `tmpfs` staging, `mem_limit`, healthcheck `doxera healthcheck`.
- Jeda terminasi orchestrator (`stop_grace_period`) lebih panjang dari `SHUTDOWN_DRAIN_DELAY` + `HTTP_SHUTDOWN_TIMEOUT`. Default 40 detik.
- Limiter login dan slot upload dihitung per instance. Dengan beberapa instance, batas efektifnya dikali jumlah instance.
- Pantau ukuran `audit_logs` dan `upload_receipts`, karena keduanya hanya bertambah pada v1.0.

## Keamanan operasional

- Secret berasal dari secret manager atau secret deployment, bukan berkas yang di-commit. Rotasi `JWT_ACCESS_SECRET` membatalkan semua access token.
- Isi `TRUSTED_PROXIES` hanya dengan alamat reverse proxy, karena nilai itu menentukan IP untuk limiter login dan audit.
- `CORS_ALLOWED_ORIGINS` hanya berisi origin klien resmi.
- Di luar development, gunakan TLS ke database (`sslmode=require` atau lebih ketat) dan ke storage (`S3_USE_SSL=true`).
- Belum ada pemindaian antivirus. Gunakan file sintetis untuk demo.
- Perlakukan log, audit, dan backup sebagai data internal.

## Pembaruan versi

1. Backup PostgreSQL dan bucket.
2. Uji migrasi dan alur upload → approval → unduh di staging dengan data sintetis.
3. Terapkan migrasi, lalu deploy binary baru. Readiness menolak bila versi skema tidak cocok.
4. Smoke test sebelum mengembalikan trafik. `migrate down` hanya untuk development.

## Backup dan restore

1. `pg_dump` (atau snapshot) PostgreSQL lebih dulu.
2. Salin bucket sesudahnya, misalnya dengan `rclone`. Urutan ini aman karena object selalu ditulis sebelum metadata di-commit, sehingga object yang lebih baru hanya menjadi orphan.
3. Uji restore di project terpisah (`make restore-test`, M04): referensi tanpa object harus nol, checksum sampel cocok, dan unduhan versi published berhasil.

Object orphan dilaporkan reconciliation read-only (M03). Hapus hanya setelah memastikan tidak ada upload yang sedang berjalan dan tidak ada referensi di database, bukan berdasarkan umur saja.
