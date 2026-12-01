# Backlog setelah v1.0

| Milestone | Arah | Yang perlu dibuktikan |
| --- | --- | --- |
| M05 | Notifikasi email asinkron dengan outbox dan worker | Pengiriman pulih setelah restart atau gagal sementara |
| M06 | OCR dan indexing isi file dengan PostgreSQL FTS | Scope departemen dan visibilitas versi berlaku pada hasil OCR |
| M07 | Retention, arsip, dan purge, termasuk `audit_logs`, `upload_receipts`, dan object | Legal hold mencegah penghapusan, purge tercatat di audit |
| M08 | Tanda tangan digital lewat provider | Status dan callback dapat diverifikasi |

## Ditunda dari v1.0

| Fitur | Catatan |
| --- | --- |
| Ganti password oleh user sendiri | `POST /me/password` dengan password lama, mencabut sesi lain |
| Arsip dokumen | Status terpisah dari soft delete, dengan aturan di pencarian dan folder |
| Pemindahan folder | Lock dua folder, pencegahan siklus, dan pemeriksaan kedalaman |
| `GET /roles` dan role kustom | Role v1.0 tetap dari seed |
| Transfer kepemilikan dokumen | Saat ini manager departemen melanjutkan bila owner pergi |
| Limiter login lintas instance | Pindah dari memori ke PostgreSQL atau Redis |
| `Idempotency-Key` opsional dan purge receipt | Mengurangi gesekan dan pertumbuhan tabel, tetapi melemahkan jaminan retry |
| Presigned URL untuk unduhan | Mengurangi trafik API, tetapi audit tidak lagi menjamin unduhan terjadi |
