# Dokumentasi Doxera

> **Status:** tahap rancangan, belum ada kode di workspace ini. Dokumentasi mengikuti [desain sistem v1.0](../SYSTEM_DESIGN.md). Kontrak API, perintah, dan contoh lokal merupakan target yang perlu diverifikasi setelah runtime tersedia.

## Mulai menggunakan Doxera

1. [Persyaratan dan instalasi lokal](getting-started/installation.md)
2. [Login, refresh token, dan izin](guides/authentication.md)
3. [Panduan cepat upload, approval, dan download](getting-started/quickstart.md)

## Panduan

- [Folder dan metadata](guides/folders-and-metadata.md)
- [Upload, versi, dan download](guides/document-versioning.md)
- [Alur persetujuan](guides/approval-workflow.md)
- [Pencarian dokumen](guides/searching-documents.md)
- [Contoh kontrak Legal](examples/legal-contract.md) dan [koleksi Postman](postman/README.md)

## Referensi

- [API HTTP](reference/api.md)
- [Konfigurasi lingkungan](reference/configuration.md)
- [Error HTTP](reference/errors.md)
- [Database dan konsistensi storage](reference/database.md)

## Operasional

- [Deployment dan pemulihan](operations/deployment.md)
- [Pemantauan dan audit](operations/monitoring.md)
- [Pemecahan masalah](operations/troubleshooting.md)
- [Keamanan operasional](operations/deployment.md#keamanan-operasional)
- [Pertanyaan umum](faq.md)

## Pengembangan

- [Kontribusi dan pengembangan lokal](../CONTRIBUTING.md), [panduan agent](../AGENTS.md), dan [roadmap](../ROADMAP.md).
- [Paket kerja implementasi](../ROADMAP.md#paket-kerja), [matriks verifikasi](ai/verification.md), [catatan keputusan](ai/decisions.md), dan [worklog](ai/worklog.md).
- [Changelog](../CHANGELOG.md) dan [backlog setelah v1.0](post-mvp.md).

## Konvensi dan pemeliharaan

- Contoh memakai `http://localhost:8080`, UUID dari fixture lokal, dan waktu UTC. Pakai HTTPS untuk akses melalui jaringan.
- Perbarui referensi API, panduan terkait, dan koleksi Postman bersama anotasi Swagger ketika kontrak HTTP berubah. Setelah runtime tersedia, periksa artefak Swagger yang dihasilkan dari kode.
- Selaraskan perubahan konfigurasi dengan [template lingkungan](../.env.example) dan panduan deployment. Selaraskan perubahan transaksi atau policy akses dengan [matriks verifikasi](ai/verification.md).
