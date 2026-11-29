# Backlog setelah v1.0

Rencana berikut berasal dari [roadmap desain](../SYSTEM_DESIGN.md#19-roadmap--definition-of-done). Milestone v1.0 ada di [roadmap](../ROADMAP.md).

| Milestone | Arah pengembangan | Hal yang perlu dibuktikan |
| --- | --- | --- |
| M05 | Notifikasi email asinkron dengan outbox dan worker | Pengiriman dapat dipulihkan setelah restart atau gagal sementara |
| M06 | OCR dan indexing hasil ekstraksi dengan PostgreSQL FTS | Scope departemen dan visibilitas versi berlaku juga pada hasil OCR |
| M07 | Retention, archive, dan purge job, termasuk retention `audit_logs` dan `upload_receipts` | Legal hold mencegah penghapusan dan keputusan purge dapat diaudit |
| M08 | Tanda tangan digital melalui provider | Status dan callback dapat diverifikasi sesuai kontrak provider |

## Fitur yang dikeluarkan dari v1.0

Fitur berikut sempat dipertimbangkan untuk v1.0 dan dipindahkan ke backlog agar cakupan portofolio tetap realistis. Tidak ada kolom, route, atau izin untuknya pada skema v1.0.

| Fitur | Catatan rancangan |
| --- | --- |
| Arsip dan unarchive dokumen | Perlu kolom `archived_at`, route `POST /documents/:id/archive` dan `/unarchive`, serta aturan di list/search dan folder kosong. Soft delete tetap tersedia di v1.0 |
| `GET /roles` | Role v1.0 berasal dari seed dan ditetapkan lewat `role_codes` pada `POST/PATCH /users` |
| Pemindahan folder | Perlu `PATCH /folders/:id` dengan `parent_id`, lock dua folder, pencegahan siklus, dan pemeriksaan kedalaman maksimal 5 |
| `POST /me/password` | Ganti password oleh user sendiri dengan password lama. Menaikkan `auth_version` dan mencabut semua sesi, sama seperti reset admin |
| Revisi metadata tanpa file baru | Perlu mengubah aturan `object_key` unik per versi atau menyimpan metadata per versi. Di v1.0 perubahan metadata versi yang sudah diputuskan hanya lewat upload file baru |
| Status draft yang tergantikan | Draft lama tetap `DRAFT` di riwayat setelah upload revisi. Status `SUPERSEDED` dapat ditambahkan bila riwayat terlalu membingungkan |
| Throttle login lintas instance | Throttle v1.0 hanya di memori per instance. Versi bersama dapat memakai PostgreSQL atau Redis |
| Ganti nama konfigurasi storage | Backend Compose dipilih di M01 (ADR-003). Mengganti nama `MINIO_*` menjadi `S3_*` ditunda agar tidak mengubah kontrak konfigurasi di tengah v1.0 |
| `Idempotency-Key` opsional dan purge receipt | Melonggarkan retry dan menghapus receipt setelah TTL mengurangi gesekan dan pertumbuhan tabel, tetapi mengubah jaminan bahwa retry selalu kembali ke hasil awal |
