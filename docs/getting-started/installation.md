# Instalasi lokal

Yang sudah bisa dijalankan sekarang hanyalah pemeriksaan skema (`bash db/check.sh`). Langkah di bawah berlaku setelah M01a selesai.

## Persyaratan

- Docker dengan Compose v2.
- GNU make dan Bash. Di Windows, gunakan Git Bash atau WSL.
- `curl` dan `jq` untuk [panduan cepat](quickstart.md).
- Go (versi di `go.mod`) hanya untuk menjalankan tes di luar Docker.

## Menjalankan

```bash
cp .env.example .env
# Ganti setiap nilai replace-with-..., lalu isi SEED_ADMIN_PASSWORD dan SEED_DEMO_PASSWORD (12+ karakter).
make dev     # docker compose up -d --build --wait
make seed    # docker compose run --rm seed
```

`make dev` menjalankan PostgreSQL dan Garage, lalu `migrate` (membuat role `doxera_api` dan menerapkan migrasi) dan `init-storage` (bucket dan key API), baru kemudian API. Bila tertahan, periksa `docker compose ps -a` dan `docker compose logs migrate init-storage`.

```bash
curl --fail-with-body http://localhost:8080/health/live
curl --fail-with-body http://localhost:8080/health/ready
```

Readiness `200` bila database siap dan versi skemanya cocok. Status storage tampil di `checks.storage`. Bila gagal, lihat [pemecahan masalah](../operations/troubleshooting.md).

`make down` menghentikan layanan dan mempertahankan volume.
