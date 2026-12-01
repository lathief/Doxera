# Panduan agent

Baca [SYSTEM_DESIGN.md](SYSTEM_DESIGN.md) dan [ROADMAP.md](ROADMAP.md) sebelum mengubah kode atau kontrak. Periksa berkas yang benar-benar ada untuk menentukan status implementasi.

- Kerjakan satu paket dari [ROADMAP.md](ROADMAP.md#paket-kerja) per perubahan.
- Skema dan proyeksi bersumber dari `db/schema.sql` dan `db/search.sql`. Setiap perubahan skema wajib lolos `make db-check` dan menambah pemeriksaan bila ada invarian baru.
- Kontrak HTTP bersumber dari `api/openapi.yaml`. Ubah spec lebih dulu, lalu handler dan tes.
- Pertahankan arah dependensi controller → usecase → port. Usecase tidak mengimpor Gin, pgx, atau SDK S3.
- Setiap mutasi menulis audit dalam transaksi yang sama dan mengikuti urutan lock folder → document → approval → version → user.
- Resource tidak ada atau tidak terlihat: `404` identik. Terlihat tetapi dilarang: `403`. Konflik state: `409`.
- Jangan menulis secret, token, password, atau isi file ke log, fixture, maupun audit.
- Verifikasi dengan perintah di [rencana uji](docs/testing/test-plan.md) dan laporkan yang belum diverifikasi.
