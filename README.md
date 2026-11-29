# Doxera

Doxera dirancang sebagai backend self-hosted untuk pengelolaan dokumen dan persetujuan internal. Satu instalasi melayani satu organisasi dengan beberapa departemen. API memakai Go dan Gin, PostgreSQL menyimpan metadata dan status, dan MinIO menyimpan file di bucket privat.

> **Status:** tahap rancangan. Workspace ini berisi dokumentasi dan desain v1.0 saja. Belum ada kode (`go.mod`, `cmd/`, Compose, migrasi), jadi perintah dan contoh di dokumentasi adalah target yang diverifikasi saat implementasi berjalan. Pelaksanaan mengikuti [roadmap](ROADMAP.md), dimulai dari jalur tipis M01.

## Cakupan v1.0

- Login dengan throttle, rotasi refresh token, logout yang langsung efektif, RBAC, dan pembatasan akses berdasarkan departemen. Admin dapat menonaktifkan user dan mereset password.
- Folder (kedalaman maksimal 5), metadata, pencarian dan pagination, serta riwayat versi biner yang immutable.
- Persetujuan satu tahap oleh approver yang ditugaskan, atas versi yang dibekukan saat diajukan (file beserta judul dan metadatanya). Pengguna berizin tetap dapat mengunduh versi approved terakhir selama revisi berjalan.
- Unduhan melalui API dan audit aktivitas sensitif. Audit mutasi disimpan bersama perubahan domain dalam transaksi PostgreSQL.

```mermaid
flowchart LR
  C[API client] --> G[Gin HTTP API]
  G --> U[Usecase]
  U --> P[(PostgreSQL)]
  U --> M[(MinIO private bucket)]
```

## Mulai di sini

| Kebutuhan | Dokumen |
| --- | --- |
| Menjelajahi dokumentasi | [Indeks dokumentasi](docs/README.md) |
| Rencana instalasi dan skenario demo (target) | [Instalasi](docs/getting-started/installation.md) dan [panduan cepat](docs/getting-started/quickstart.md) |
| Mengintegrasikan API | [Referensi HTTP](docs/reference/api.md) dan [Postman](docs/postman/README.md) |
| Memahami versi dan persetujuan | [Versi dokumen](docs/guides/document-versioning.md) dan [alur persetujuan](docs/guides/approval-workflow.md) |
| Menjalankan instalasi | [Deployment](docs/operations/deployment.md), [pemantauan](docs/operations/monitoring.md), dan [keamanan operasional](docs/operations/deployment.md#keamanan-operasional) |
| Mengimplementasikan rancangan | [Desain sistem](SYSTEM_DESIGN.md), [roadmap](ROADMAP.md), dan [panduan agent](AGENTS.md) |

## Batasan v1.0

Akses dokumen mengikuti scope departemen, dengan cakupan lintas departemen bagi admin sesuai policy. Approval memakai satu tahap dan satu approver. Unduhan dialirkan lewat API. OCR, antivirus, tanda tangan digital, dan tautan publik berada di luar cakupan baseline. Crash di antara penulisan MinIO dan commit PostgreSQL dapat menyisakan object orphan. Audit bersifat application-level. Tabel `audit_logs` dan `upload_receipts` hanya bertambah dan retention-nya belum ada. Throttle login dan batas upload dihitung per instance. Metadata versi yang sudah diputuskan hanya berubah lewat upload file baru. Tidak ada notifikasi. Arsip dokumen, pemindahan folder, `GET /roles`, dan ganti password mandiri belum tersedia. Upstream MinIO tidak lagi dipelihara (lihat ADR-003 di [catatan keputusan](docs/ai/decisions.md)). Lihat [backlog setelah v1.0](docs/post-mvp.md).

## Kontribusi

Lihat [panduan kontribusi](CONTRIBUTING.md), [perubahan dokumentasi](CHANGELOG.md), dan [status pelaporan keamanan](SECURITY.md).
