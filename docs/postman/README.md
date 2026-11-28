# Postman Doxera

> Request mengikuti rancangan v1.0 dan belum bisa dijalankan karena belum ada API. Jalankan setelah runtime lokal dan `make seed` tersedia. Deskripsi tiap request menyebut milestone-nya (M01 hanya jalur tipis tanpa folder). DTO yang belum ditentukan di blueprint masih berupa contoh.

Impor [koleksi Doxera](Doxera.postman_collection.json) dan [environment lokal](Doxera.local.postman_environment.json), lalu pilih environment **Doxera Local**. Masukkan `SEED_DEMO_PASSWORD` sebagai `password`, serta token dan `new_password` (untuk reset admin) sebagai nilai lokal. Impor menggunakan format koleksi Postman v2.1. [Panduan impor Postman](https://learning.postman.com/docs/getting-started/importing-and-exporting/importing-data/).

1. Mulai dari **Sistem → Liveness** dan **Readiness**. `base_url` menunjuk root server dan `api_base` menunjuk prefix v1.
2. Jalankan **Identitas → Login** sebagai contributor, salin access token dan refresh token hasil login ke `access_token` dan `refresh_token`. Gunakan akun role yang sesuai ketika berganti peran. **Logout** memakai bearer access token dan body kosong.
3. Pada **Dokumen → Upload dokumen**, pilih [PDF sintetis v1](../examples/contract-v1.pdf) untuk field file dan isi `upload_idempotency_key`. Gunakan request **Upload revisi** dengan file dan key baru. Ulangi key serta isi yang sama jika respons hilang. Field folder pada upload awal opsional.
4. Salin ID dari respons atau fixture ke `document_id`, `version_id`, `approver_id`, dan `approval_id`. Isi `version_id` dan `draft_revision` dari `data.latest_version_id` dan `data.draft_revision` pada respons draft yang sama sebelum PATCH atau submit. Ambil `approver_id` lewat **Identitas → Cari approver yang memenuhi syarat**, sedangkan `approval_id` adalah ID request.
5. Jalankan submit sebagai contributor. Periksa `review_snapshot` dan versi file pada task sebelum putuskan sebagai assigned approver. Gunakan request **Cancel** sebagai pengaju atau pengelola berizin jika draft perlu diajukan ulang. Baca ulang detail dan unduh dengan akun berizin.
6. Ulangi skenario dengan actor departemen lain. Cocokkan hasil dengan [skenario demo](../examples/legal-contract.md) dan [referensi error](../reference/errors.md).

Contoh respons didokumentasikan di [referensi API](../reference/api.md). Regenerasi Swagger dan selaraskan koleksi ini saat route, permission, DTO, dan status aktual tersedia.
