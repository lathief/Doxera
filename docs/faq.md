# Pertanyaan umum

## Apakah Doxera sudah bisa dijalankan?

Belum. Yang sudah bisa dijalankan adalah pemeriksaan skema `bash db/check.sh`. Kode aplikasi dimulai di M01a, lihat [roadmap](../ROADMAP.md).

## Apa yang diunduh saat dokumen sedang direvisi?

Versi approved terakhir. Draft, pengajuan pending, dan revisi yang ditolak tidak mengubahnya. Lihat [versi dokumen](guides/document-versioning.md).

## Bagaimana memperbaiki file draft yang salah?

Unggah revisi baru. Draft lama menjadi `SUPERSEDED`. Bila hanya metadata versi yang sudah diputuskan yang salah, buat revisi dengan `copy_from_version_no` tanpa mengunggah ulang (M02).

## Siapa yang bisa melihat draft?

Owner, approver yang sedang ditugaskan, manager departemen, dan admin. Viewer hanya melihat versi published.

## Mengapa saya tidak bisa menyetujui dokumen sendiri?

Pengaju, owner, dan pembuat versi tidak boleh menjadi approver, termasuk admin. Karena itu setiap departemen butuh minimal dua reviewer.

## Bisakah mencari isi PDF?

Belum. Pencarian v1.0 memakai judul, kode, kategori, dan metadata. OCR ada di [backlog](post-mvp.md).

## Apa yang terjadi pada file saat dokumen dihapus?

Dokumen di-soft-delete dan tidak muncul lagi, tetapi file dan riwayatnya tetap ada. Kebijakan purge ada di M07.
