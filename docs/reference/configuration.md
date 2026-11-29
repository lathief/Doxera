# Konfigurasi lingkungan

Nilai berikut berasal dari contoh konfigurasi pada [desain sistem](../../SYSTEM_DESIGN.md#172-environment-variables). [`.env.example`](../../.env.example) adalah template pengembangan lokal. Loader belum ada, jadi konfirmasi nilai wajib, validasi, dan default saat loader diimplementasikan.

| Variabel | Nilai contoh | Fungsi |
| --- | --- | --- |
| `APP_ENV` | `development` | Lingkungan aplikasi |
| `HTTP_HOST` | `0.0.0.0` | Alamat bind API |
| `HTTP_PORT` | `8080` | Port API |
| `HTTP_READ_HEADER_TIMEOUT` | `5s` | Batas waktu membaca header request. Pendek agar koneksi lambat (slowloris) tidak menahan slot |
| `HTTP_READ_TIMEOUT` | `60s` | Batas waktu baca HTTP, global untuk semua route |
| `HTTP_WRITE_TIMEOUT` | `300s` | Batas waktu tulis HTTP, global. Membatasi lama satu unduhan streaming |
| `HTTP_SHUTDOWN_TIMEOUT` | `30s` | Waktu tunggu request in-flight saat graceful shutdown |
| `TRUSTED_PROXIES` | Kosong | CIDR proxy tepercaya, dipisah koma. Hanya dari alamat ini `X-Forwarded-For` dipakai untuk IP klien (throttle dan audit) |
| `POSTGRES_DB`, `POSTGRES_USER`, `POSTGRES_PASSWORD` | `doxera`, `doxera`, placeholder | Database bersama dan akun bootstrap/migrator. API hanya menerima nama database |
| `POSTGRES_APP_PASSWORD` | Password runtime terpisah | Password login `doxera_api` yang diprovision oleh `init-db-role` |
| `DATABASE_URL` | Override untuk API di luar Compose | URL dengan login runtime non-owner |
| `MIGRATION_DATABASE_URL` | Override untuk migrator di luar Compose | URL dengan login pemilik skema untuk migrasi |
| `DB_MAX_CONNS` | `20` | Batas koneksi pgxpool |
| `JWT_ACCESS_SECRET` | Ganti placeholder dengan secret acak | Penandatangan access token HS256. Minimal 32 byte, startup gagal bila lebih pendek |
| `JWT_ACCESS_TTL` | `15m` | Umur access token |
| `JWT_REFRESH_TTL` | `168h` | Umur absolut refresh session sejak login |
| `LOGIN_MAX_ATTEMPTS` | `5` | Jumlah login gagal per kombinasi IP dan email dalam `LOGIN_WINDOW` sebelum `429`. Dihitung di memori per instance |
| `LOGIN_WINDOW` | `15m` | Jendela waktu throttle login |
| `LOGIN_THROTTLE_MAX_KEYS` | `10000` | Jumlah kunci maksimal di map throttle. Saat penuh, entri paling lama dibuang |
| `AUTH_HASH_CONCURRENCY` | `2` | Jumlah verifikasi/hash Argon2id serentak per instance. Melebihi antrean memberi `503 SERVICE_BUSY` |
| `SEED_ADMIN_PASSWORD` | Kosong | Password admin untuk `make seed`. Minimal 12 karakter. Seed menolak berjalan jika kosong |
| `SEED_DEMO_PASSWORD` | Kosong | Password akun demo untuk `make seed`. Akun demo hanya dibuat saat `APP_ENV=development` |
| `MINIO_ENDPOINT` | `minio:9000` | Endpoint API MinIO |
| `MINIO_ROOT_USER`, `MINIO_ROOT_PASSWORD` | `doxera-root-local`, placeholder | Hanya untuk MinIO dan service `init-bucket` |
| `MINIO_ACCESS_KEY` | `doxera-local` | Identitas service account MinIO |
| `MINIO_SECRET_KEY` | Ganti placeholder | Secret service account MinIO |
| `MINIO_BUCKET` | `doxera-documents` | Bucket privat untuk file |
| `MINIO_USE_SSL` | `false` | TLS pada koneksi MinIO |
| `MAX_UPLOAD_BYTES` | `26214400` | Batas byte satu part file, 25 MiB |
| `MAX_UPLOAD_REQUEST_BYTES` | `27262976` | Batas seluruh body multipart, 26 MiB. Harus lebih besar dari batas file |
| `MAX_CONCURRENT_UPLOADS` | `4` | Slot upload aktif per instance, mencakup parsing, staging, dan cleanup |
| `LOG_LEVEL` | `info` | Level log aplikasi |

Nama host `postgres` dan `minio` mengasumsikan API berjalan di jaringan Compose. Untuk proses API yang berjalan langsung di host, gunakan alamat dependensi yang dapat dijangkau dari host. Untuk batas body pada proxy, gunakan batas request multipart. API tetap menerapkan batas file dan jumlah staging aktif. Selaraskan timeout dengan ukuran file yang didukung. Untuk lingkungan terakses jaringan, ikuti [panduan deployment](../operations/deployment.md) dan [threat model](../../SYSTEM_DESIGN.md#16-security-threats-dan-mitigations).
