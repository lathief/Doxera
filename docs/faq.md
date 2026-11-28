# Pertanyaan umum

## Apakah Doxera bisa dijalankan sekarang?

Belum. Workspace ini berisi rancangan v1.0 dan dokumentasi, tanpa kode. [Instalasi](getting-started/installation.md) dan [panduan cepat](getting-started/quickstart.md) adalah skenario untuk diverifikasi setelah runtime tersedia.

## Apa yang diunduh saat dokumen direvisi?

Endpoint download default memakai versi approved terakhir. Jika v2 masih draft, pending, atau ditolak, v1 yang sudah approved tetap tersedia sesuai izin. Lihat [versi dokumen](guides/document-versioning.md).

## Siapa yang bisa meninjau draft?

Owner, approver yang ditugaskan, dan actor lain yang memenuhi policy akses unpublished. Role dan scope departemen berlaku bersama. Pihak lain tidak melihat approval itu sama sekali dan menerima `404`.

## Bagaimana memperbaiki file draft yang salah?

Unggah revisi baru. Upload diizinkan saat current masih `DRAFT`. Draft lama tetap `DRAFT` di riwayat dan tidak bisa diajukan. Lihat [versi dokumen](guides/document-versioning.md).

## Mengapa saya tidak bisa menyetujui dokumen saya sendiri?

Pengaju, owner dokumen, dan pembuat versi tidak boleh menjadi approver, termasuk admin. Setiap departemen perlu minimal dua approver. Akun demo sudah menyediakannya.

## Bagaimana mengganti password?

Admin mereset password lewat `POST /users/:id/password-reset`. Ganti password oleh user sendiri belum tersedia di v1.0 dan ada di [backlog](post-mvp.md). Lihat [autentikasi dan izin](guides/authentication.md).

## Bisakah saya mencari isi PDF?

Pencarian v1.0 memakai judul, kode, kategori, dan metadata. Ekstraksi isi file berada pada [backlog setelah v1.0](post-mvp.md).

## Apa dampak soft delete terhadap file?

Resource berhenti muncul dalam akses normal. Kebijakan purge dan retention memerlukan proses terpisah. Simpan backup PostgreSQL serta MinIO untuk memulihkan relasi dan file. Lihat [deployment](operations/deployment.md).
