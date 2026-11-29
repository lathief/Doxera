# Database dan object storage

Rujukan skema, ERD, dan DDL rancangan ada di [Data Model dan ERD](../../SYSTEM_DESIGN.md#7-data-model-dan-erd). PostgreSQL menyimpan identitas, izin, folder, metadata, status, audit, dan referensi object. MinIO menyimpan file biner pada key unik per versi.

| Data | Invarian |
| --- | --- |
| `folders` | Parent satu departemen dan nama sibling aktif unik, termasuk folder root |
| `documents` | Composite FK menjaga pointer versi milik dokumen dan folder milik departemen. FK pointer `current_version_id` dan `published_version_id` bersifat `DEFERRABLE INITIALLY DEFERRED`, diperiksa saat COMMIT. Kode dibuat server melalui sequence PostgreSQL. Tidak ada kolom arsip pada v1.0 |
| `upload_receipts` | Key unik per actor dan scope (`create` atau `document:<uuid>`, kolom `varchar(64)`). Hash serta hasil disimpan bersama versi dan audit. Tidak dipurge pada v1.0 |
| `document_versions` | `(document_id, version_no)` dan `object_key` unik. Object immutable. Menyimpan `title`, `description`, `category`, `metadata` (objek `jsonb`, indeks GIN), dan `draft_revision` per versi. Field bisnis hanya dapat diubah saat `DRAFT`, dan PATCH efektif menaikkan `draft_revision` versi itu di transaksi yang sama. Sejak `PENDING_APPROVAL` baris membeku dan menjadi isi yang ditinjau serta dipublikasikan |
| `approval_requests` | Maksimal satu `PENDING` per dokumen dan satu hasil `APPROVED`/`REJECTED` per versi. Tidak menyimpan salinan isi, karena versi yang ditinjau sudah membeku |
| `users`, `refresh_sessions` | `auth_version` mengikat JWT dan refresh session pada versi kredensial. Refresh dan logout lock user → sesi. Nonaktif/reset menaikkan versi dan mencabut semua sesi dalam transaksi |
| `audit_logs` | Hanya bertambah pada v1.0, retention di M07. Migrator memiliki tabel. Akun `doxera_api` mendapat `INSERT` dan `SELECT` saja. Mutasi domain dan audit berhasil atau rollback bersama |

Untuk dokumen baru, urutan insert dalam satu transaksi adalah `documents` (pointer terisi), `document_versions` (beserta isi dan metadata), `upload_receipts`, lalu `audit_logs`. Draft lama yang tergantikan revisi tetap berstatus `DRAFT`. Gunakan row lock dokumen saat menentukan nomor versi. Untuk perubahan status approval, urutan lock adalah dokumen → request approval bila ada → versi. Untuk create subfolder, upload ke folder, dan delete folder, lock folder yang sama lalu cek state di transaksi. Jika operasi juga perlu lock dokumen, ambil folder dahulu. Gunakan executor yang terikat transaksi untuk setiap write terkait.

Upload ke MinIO mendahului commit metadata, receipt, dan audit. Receipt mencatat hasil yang dikembalikan jika client mengulang upload yang sama. Hapus object baru sebagai kompensasi hanya setelah rollback terkonfirmasi atau jika COMMIT belum dikirim. Jika hasil commit tidak pasti, pertahankan object dan cocokkan `version_id` serta `object_key` pada PostgreSQL primary. Jika belum dapat dipastikan, kembalikan `503 UPLOAD_COMMIT_UNKNOWN` dan catat korelasi request. Reconciliation M03 melaporkan kandidat secara read-only. Lihat [deployment](../operations/deployment.md) untuk backup/restore dan [matriks verifikasi](../ai/verification.md) untuk kasus gagal dan concurrency.
