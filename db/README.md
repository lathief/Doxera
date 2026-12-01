# Rancangan database

| Berkas | Isi |
| --- | --- |
| [`schema.sql`](schema.sql) | Skema v1.0: tabel, constraint, trigger integritas versi, indeks, dan hak akun `doxera_api`. Menjadi migrasi 000001 |
| [`search.sql`](search.sql) | Fungsi proyeksi `visible_documents(...)` untuk list, detail, filter, dan total |
| [`design-checks.sql`](design-checks.sql) | Pemeriksaan C01–C11: FK ditunda, trigger, satu versi terbuka, alasan keputusan, proyeksi per actor, pemakaian indeks GIN, hak akun runtime |
| [`check.sh`](check.sh) | Menjalankan semuanya di container PostgreSQL 18 sementara |

```bash
bash db/check.sh   # atau: make db-check
```

Butuh Docker dan Bash (Git Bash atau WSL di Windows). Hasil sukses diakhiri `design-checks: all checks passed (C01-C11)`.
