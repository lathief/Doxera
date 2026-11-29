# Upload, versi, dan unduhan

Upload awal ke `POST /api/v1/documents` membuat dokumen beserta versi pertama berstatus `DRAFT`. File dibaca melalui API. Desain menerima PDF, JPG/JPEG, PNG, dan DOCX yang lolos pemeriksaan tipe serta konten. Batas file contoh adalah 25 MiB dan dapat disesuaikan lewat [konfigurasi](../reference/configuration.md).

Untuk revisi, kirim multipart dengan field `file` dan header `Idempotency-Key` ke `POST /api/v1/documents/:id/versions`. Gunakan key dan file yang sama bila respons hilang. Gunakan key baru untuk revisi baru. Setiap revisi membuat object MinIO dan nomor versi baru. Dokumen harus aktif dan current version tidak sedang pending approval. Revisi boleh diunggah saat current masih `DRAFT`. Revisi baru menjadi current, dan draft lama tetap `DRAFT` di riwayat tanpa bisa diajukan. Inilah cara memperbaiki file draft yang salah. Gunakan `GET /api/v1/documents/:id/versions` untuk membaca riwayat sesuai izin.

| Peristiwa | Current | Published |
| --- | --- | --- |
| Upload v1 | v1 `DRAFT` | Kosong |
| Ajukan v1 | v1 `PENDING_APPROVAL` | Kosong |
| Setujui v1 | v1 `APPROVED` | v1 |
| Upload revisi | v2 `DRAFT` | v1 |
| Tolak revisi v2 | v2 `REJECTED` | v1 |
| Upload revisi baru saat v2 masih `DRAFT` (file v2 salah) | v3 `DRAFT`, v2 tetap `DRAFT` di riwayat dan tidak bisa diajukan | v1 |
| Setujui v3 | v3 `APPROVED` | v3 |

`GET /api/v1/documents/:id/download` mengunduh versi published dan memerlukan permission `documents.download`. Untuk memilih nomor versi, gunakan `GET /api/v1/documents/:id/versions/:versionNo/download`. Scope departemen dan izin melihat versi tetap berlaku. Jika dokumen tidak terlihat atau versi spesifik tidak berizin untuk dilihat, hasilnya `404 DOCUMENT_NOT_FOUND`. Tindakan unduh yang dilarang pada resource yang terlihat menghasilkan `403`. Jika actor berizin meminta unduhan default tetapi belum ada published version, hasilnya `409 DOCUMENT_NOT_PUBLISHED`. Lihat [referensi error](../reference/errors.md).

Setiap versi menyimpan file dan isinya sendiri: judul, deskripsi, kategori, dan metadata. Upload revisi menyalin isi itu dari current, kecuali field yang Anda kirim bersama file. PATCH mengubah isi versi current `DRAFT`. Kirim versi dan revision yang dibaca sebelum mengedit. Jika `409 VERSION_CONFLICT`, baca detail terbaru sebelum mencoba lagi. Saat current pending, batalkan pengajuan sebelum mengedit. Saat current sudah diputuskan, buat revisi baru. Binary tidak pernah berubah, dan isi versi membeku sejak diajukan. Batasan v1.0: metadata versi yang sudah diputuskan hanya berubah lewat upload file baru. Detail current draft mengembalikan `draft_revision` milik versi itu. Nilainya mulai dari `1` untuk setiap versi baru dan bertambah setelah PATCH efektif atau cancel. Respons replay upload mengulangi revision hasil awal. Baca detail sebelum mengajukan draft yang telah berubah. Viewer melihat isi versi published, yang sama persis dengan yang disetujui. Lihat [folder dan metadata](folders-and-metadata.md) dan [alur approval](approval-workflow.md).
