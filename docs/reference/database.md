# Database dan object storage

Skema: [`db/schema.sql`](../../db/schema.sql). Proyeksi pencarian: [`db/search.sql`](../../db/search.sql). Invarian per tabel: [SYSTEM_DESIGN §7](../../SYSTEM_DESIGN.md#7-data-model-dan-erd). Pemeriksaan: `bash db/check.sh`.

## Yang dijaga database

| Invarian | Mekanisme |
| --- | --- |
| Pointer versi milik dokumen yang sama | Composite FK, ditunda sampai COMMIT |
| Versi published berstatus `APPROVED` | Constraint trigger ditunda |
| Satu versi terbuka (`DRAFT` atau `PENDING_APPROVAL`) per dokumen | Indeks unik parsial |
| Kolom file tidak berubah, field bisnis hanya berubah saat `DRAFT`, transisi status sah | Trigger `document_versions_guard` |
| Satu `PENDING` per dokumen, satu hasil approve/reject per versi | Indeks unik parsial |
| Keputusan punya `decided_at`/`decided_by`, reject dan cancel punya alasan | CHECK |
| Folder dan dokumen satu departemen | Composite FK |
| Akun API tidak bisa mengubah audit atau menghapus data bisnis | GRANT per objek |

## Yang dijaga aplikasi

- Scope departemen, permission, dan review independen.
- Urutan lock: folder → document → approval → version → user. Folder dan user `FOR SHARE` kecuali saat diubah.
- Kedalaman folder maksimal 5.
- Kompensasi storage: object baru dihapus hanya setelah rollback terkonfirmasi. Bila commit tidak pasti, object dipertahankan dan receipt dicek di primary.

## Migrasi

- `db/schema.sql` dan `db/search.sql` menjadi migrasi 000001. Migrasi berikutnya bernomor dengan up/down.
- Job `migrate` membuat role `doxera_api` secara idempoten lebih dulu, dengan password dari environment, bukan dari SQL versioned.
- Readiness menolak bila versi skema di database berbeda dari versi yang di-embed di binary.
