# Konfigurasi

Loader membaca environment saat startup dan menolak start bila ada nilai invalid. [`.env.example`](../../.env.example) memuat variabel yang biasa diubah. Variabel lain di tabel memakai default.

**Aturan di luar `APP_ENV=development`:** nilai berawalan `replace-with-` ditolak, `DATABASE_URL` wajib `sslmode=require` atau lebih ketat, `S3_USE_SSL` wajib `true`, dan `SWAGGER_ENABLED=true` ditolak.

## API

| Variabel | Wajib | Default | Validasi dan fungsi |
| --- | --- | --- | --- |
| `APP_ENV` | Ya | — | `development`, `staging`, atau `production` |
| `HTTP_HOST`, `HTTP_PORT` | | `0.0.0.0`, `8080` | Alamat listener publik |
| `HTTP_READ_HEADER_TIMEOUT` | | `5s` | Batas membaca header, menahan slowloris |
| `HTTP_READ_TIMEOUT`, `HTTP_WRITE_TIMEOUT` | | `30s`, `60s` | Untuk route biasa |
| `HTTP_UPLOAD_TIMEOUT` | | `10m` | Deadline baca route upload, diperpanjang lewat `http.ResponseController` |
| `HTTP_DOWNLOAD_TIMEOUT` | | `30m` | Deadline tulis route unduhan |
| `HTTP_SHUTDOWN_TIMEOUT` | | `30s` | Waktu tunggu request berjalan saat shutdown |
| `SHUTDOWN_DRAIN_DELAY` | | `5s` | Jeda antara readiness `503` dan berhenti menerima koneksi |
| `TRUSTED_PROXIES` | | kosong | CIDR dipisah koma. Kosong berarti `X-Forwarded-For` tidak dipercaya |
| `CORS_ALLOWED_ORIGINS` | | kosong | Origin dipisah koma. Kosong berarti tidak ada origin yang diizinkan |
| `SWAGGER_ENABLED` | | `false` | Menyajikan `/swagger/*` |
| `METRICS_ADDR` | | `127.0.0.1:9090` | Listener terpisah untuk `/metrics` (M03) |
| `LOG_LEVEL` | | `info` | `debug`, `info`, `warn`, `error` |

## Database

| Variabel | Wajib | Default | Validasi dan fungsi |
| --- | --- | --- | --- |
| `DATABASE_URL` | Ya (API) | — | URL role `doxera_api`. Compose menyusunnya dari `POSTGRES_APP_PASSWORD` |
| `MIGRATION_DATABASE_URL` | Ya (migrate di luar Compose) | — | URL role pemilik skema |
| `POSTGRES_DB`, `POSTGRES_USER`, `POSTGRES_PASSWORD` | Compose | — | Database dan akun bootstrap/migrator. Tidak diteruskan ke API |
| `POSTGRES_APP_PASSWORD` | Compose | — | Password `doxera_api`, harus aman untuk URL |
| `DB_MAX_CONNS` | | `20` | Harus di bawah `max_connections` server |
| `DB_QUERY_TIMEOUT` | | `5s` | Timeout setiap query |
| `AUDIT_TIMEOUT` | | `2s` | Timeout transaksi audit unduhan |

## Autentikasi

| Variabel | Wajib | Default | Validasi dan fungsi |
| --- | --- | --- | --- |
| `JWT_ACCESS_SECRET` | Ya | — | Minimal 32 byte. Rotasi membatalkan semua access token |
| `JWT_ACCESS_TTL` | | `15m` | Harus lebih kecil dari `JWT_REFRESH_TTL` |
| `JWT_REFRESH_TTL` | | `168h` | Umur absolut sesi sejak login |
| `LOGIN_MAX_ATTEMPTS` | | `5` | Per IP + email dalam 15 menit |
| `LOGIN_IP_MAX_ATTEMPTS` | | `50` | Per IP dalam 15 menit, diperiksa sebelum hashing |
| `LOGIN_EMAIL_MAX_ATTEMPTS` | | `20` | Per email dari IP mana pun dalam 15 menit |
| `AUTH_HASH_CONCURRENCY` | | `2` | Verifikasi Argon2id serentak. Setiap slot memakai ±64 MiB |
| `SEED_ADMIN_PASSWORD`, `SEED_DEMO_PASSWORD` | Ya (seed) | — | 12–128 karakter. Hanya dibaca `cmd/seed` |

Konstanta (bukan env): jendela limiter 15 menit, maksimal 10.000 kunci per limiter, toleransi pemakaian ulang refresh 30 detik, Argon2id 64 MiB / 3 iterasi / 1 thread.

## Object storage

| Variabel | Wajib | Default | Validasi dan fungsi |
| --- | --- | --- | --- |
| `S3_ENDPOINT` | Ya | — | Contoh lokal `http://garage:3900` |
| `S3_REGION` | | `garage` | Region yang diharapkan backend |
| `S3_BUCKET` | Ya | — | Bucket privat |
| `S3_ACCESS_KEY_ID`, `S3_SECRET_ACCESS_KEY` | Ya | — | Key yang hanya boleh membaca dan menulis bucket ini. Untuk Garage: ID `GK` + 24 hex, secret 64 hex |
| `S3_USE_SSL` | | `false` | Wajib `true` di luar development |
| `STORAGE_OP_TIMEOUT` | | `30s` | Timeout operasi storage di luar streaming |
| `GARAGE_RPC_SECRET`, `GARAGE_ADMIN_TOKEN` | Compose | — | Hanya untuk container Garage dan `init-storage` |

## Upload

| Variabel | Wajib | Default | Validasi dan fungsi |
| --- | --- | --- | --- |
| `MAX_UPLOAD_BYTES` | | `26214400` (25 MiB) | Batas satu file |
| `MAX_UPLOAD_REQUEST_BYTES` | | `27262976` (26 MiB) | Batas body multipart. Harus lebih besar dari batas file. Selaraskan dengan batas body reverse proxy |
| `MAX_CONCURRENT_UPLOADS` | | `4` | Slot staging per instance |
| `UPLOAD_STAGING_DIR` | | `/tmp/doxera-staging` | Direktori `tmpfs`. Ukuran minimal `MAX_CONCURRENT_UPLOADS × MAX_UPLOAD_BYTES` + 25% |
