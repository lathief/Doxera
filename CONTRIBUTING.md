# Kontribusi

## Alur kerja

1. Pilih satu paket dari [roadmap](ROADMAP.md#paket-kerja). Satu paket, satu PR, commit mengikuti [Conventional Commits](https://www.conventionalcommits.org/).
2. Tulis deskripsi task: perilaku, route, aturan bisnis, perubahan skema, error, dan tes yang membuktikan.
3. Untuk endpoint baru atau yang berubah: ubah `api/openapi.yaml`, lalu handler dan tes. Swagger UI dan Postman diturunkan dari spec.
4. Untuk perubahan skema: ubah `db/schema.sql` atau `db/search.sql`, tambah pemeriksaan di `db/design-checks.sql` bila ada invarian baru, lalu buat migrasi bernomor dengan up/down.
5. Sebelum merge: `make check` dan satu alur end-to-end.

## Aturan

- Arah dependensi controller → usecase → port. SQL hanya di `repository/postgres`, operasi storage hanya di `storage/s3`.
- Jangan melonggarkan scope departemen demi membuat tes lolos.
- Setiap mutasi menjawab dua pertanyaan: perlu transaksi apa, dan audit apa.
- Object storage immutable. Jangan menimpa versi lama.
- Query terparameter, `context.Context` diteruskan, error bertipe.
- Jangan menambah Redis, broker, atau library besar tanpa ADR.
- Gunakan data sintetis. `.env` tidak pernah di-commit, salin dari [`.env.example`](.env.example).

Laporan keamanan lewat [SECURITY.md](SECURITY.md).
