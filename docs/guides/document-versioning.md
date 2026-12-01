# Upload, versi, dan unduhan

## Upload dokumen baru

`POST /api/v1/documents` (multipart) dengan header `Idempotency-Key` membuat dokumen dan versi 1 berstatus `DRAFT`.

- Tipe file: PDF, JPG/JPEG, PNG, DOCX. Isi file harus cocok dengan tipenya. Ukuran default maksimal 25 MiB.
- Field: `file`, `title`, `description`, `category`, `metadata` (teks JSON objek), dan `folder_id` mulai M02.
- Bila respons hilang, ulangi dengan key, file, dan field yang sama untuk mendapat hasil awal. Upload baru selalu memakai key baru.

## Revisi

`POST /api/v1/documents/:id/versions` (multipart, `Idempotency-Key`) membuat versi berikutnya.

- Sumber file: `file` baru, atau `copy_from_version_no` (M02) untuk memakai ulang file versi lama tanpa mengunggah lagi. Cara kedua berguna saat hanya metadata yang perlu diperbaiki.
- Judul, deskripsi, kategori, dan metadata disalin dari versi current, kecuali yang Anda kirim.
- Ditolak `409 DOCUMENT_PENDING_APPROVAL` selama versi current sedang ditinjau.
- Bila versi current masih `DRAFT`, draft itu menjadi `SUPERSEDED`. Ini cara memperbaiki file draft yang salah.

| Peristiwa | Current | Published |
| --- | --- | --- |
| Upload v1 | v1 `DRAFT` | — |
| Ajukan dan setujui v1 | v1 `APPROVED` | v1 |
| Upload v2 | v2 `DRAFT` | v1 |
| File v2 salah, upload v3 | v3 `DRAFT`, v2 `SUPERSEDED` | v1 |
| Ajukan v3, ditolak | v3 `REJECTED` | v1 |
| Revisi v4, disetujui | v4 `APPROVED` | v4 |

Riwayat: `GET /api/v1/documents/:id/versions`, hanya versi yang boleh Anda lihat.

## Edit metadata draft

`PATCH /api/v1/documents/:id` mengubah judul, deskripsi, kategori, atau metadata versi current `DRAFT`.

- Wajib menyertakan `version_id` dan `draft_revision` dari detail yang Anda baca. Bila orang lain mengubahnya lebih dulu: `409 VERSION_CONFLICT`. Baca ulang lalu terapkan perubahan Anda.
- Saat versi sedang ditinjau, batalkan pengajuan dulu. Saat versi sudah diputuskan, buat revisi.
- Setiap versi menyimpan isinya sendiri. Viewer melihat isi versi published yang sama persis dengan yang disetujui.

## Unduhan

| Endpoint | Mengunduh |
| --- | --- |
| `GET /api/v1/documents/:id/download` | Versi published. Belum ada: `409 DOCUMENT_NOT_PUBLISHED` |
| `GET /api/v1/documents/:id/versions/:versionNo/download` | Versi tertentu yang boleh Anda lihat |

Butuh permission `documents.download`. Setiap unduhan dicatat di audit sebelum file dikirim. Bila audit gagal, Anda mendapat `503 AUDIT_UNAVAILABLE` dan bisa mengulang. Lihat [referensi error](../reference/errors.md).
