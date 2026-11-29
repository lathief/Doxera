# Instalasi lokal

> **Status:** rencana, belum dapat dijalankan. Workspace ini belum memiliki kode, `compose.yaml`, `Dockerfile`, atau migrasi. Langkah di bawah adalah target untuk M01 dan diverifikasi setelah implementasi tersedia. Lihat [paket kerja](../../ROADMAP.md#paket-kerja).

## Persyaratan (target)

- Docker dengan Compose v2 untuk API, PostgreSQL, dan MinIO.
- `curl` dan `jq` untuk contoh Bash. Pengguna Windows dapat memakai Git Bash atau WSL.
- Go 1.25 atau lebih baru untuk menjalankan tes di luar Docker.
- [PDF sintetis v1](../examples/contract-v1.pdf) sudah disertakan untuk demo upload.

## Menyiapkan dependensi (target)

Dari root Doxera, salin template [`.env.example`](../../.env.example). Isi password bootstrap PostgreSQL dan `POSTGRES_APP_PASSWORD` yang berbeda. Isi kredensial root dan service account MinIO yang terpisah. Isi juga `SEED_ADMIN_PASSWORD` dan `SEED_DEMO_PASSWORD` (minimal 12 karakter). Seed menolak berjalan tanpa keduanya.

```bash
cp .env.example .env
docker compose up --build -d
make seed
```

Rencana Compose: `init-db-role` menyiapkan login `doxera_api` setelah PostgreSQL sehat, lalu `migrate` berjalan. `init-bucket` berjalan setelah MinIO sehat. API mulai setelah migrasi dan init bucket berhasil. Jika startup tertahan, lihat `docker compose ps -a` dan `docker compose logs init-db-role migrate init-bucket`. MinIO dibangun dari source yang dipin karena upstream tidak lagi menerbitkan image resmi, sehingga build pertama dapat memerlukan beberapa menit.

```bash
curl --fail-with-body http://localhost:8080/health/live
curl --fail-with-body http://localhost:8080/health/ready
```

Liveness memeriksa proses API. Readiness memerlukan koneksi PostgreSQL dan akses baca bucket privat dengan kredensial service account. Jika readiness gagal, lihat [pemecahan masalah](../operations/troubleshooting.md). Lanjutkan ke [panduan cepat](quickstart.md) setelah `make seed` berhasil.

Gunakan `docker compose down` untuk menghentikan layanan lokal dan mempertahankan volume.
