# Contoh kontrak Legal

Skenario desain v1.0. Jalankan [panduan cepat](../getting-started/quickstart.md) untuk menerbitkan v1. Gunakan fixture sintetis, token berbeda per peran, dan kumpulan ID yang berasal dari respons API.

| Actor fixture | Peran | Departemen |
| --- | --- | --- |
| `staff.legal@doxera.local` | `CONTRIBUTOR` | Legal |
| `manager.legal@doxera.local` | `APPROVER` | Legal |
| `approver.legal@doxera.local` | `APPROVER` (kedua) | Legal |
| `staff.finance@doxera.local` | `CONTRIBUTOR` | Finance |
| `manager.finance@doxera.local`, `approver.finance@doxera.local` | `APPROVER` | Finance |
| `admin@doxera.local` | `SYSTEM_ADMIN` | Sesuai seed lokal |

Password akun berasal dari `SEED_DEMO_PASSWORD` dan `SEED_ADMIN_PASSWORD` yang Anda isi di `.env`. Setiap departemen punya dua approver agar dokumen milik seorang approver tetap bisa ditinjau approver lain.

Langkah 1 memakai folder dan baru tersedia mulai M02. Pada M01, lewati langkah 1 dan upload tanpa `folder_id`. Langkah 3 dan seterusnya (revisi, riwayat, cancel, metadata search) juga mulai M02 dan M03.

1. Buat folder `Contracts` melalui API folder sebagai actor Legal yang punya izin. Saat upload v1, gunakan `folder_id` dari respons folder.
2. Login sebagai Finance Contributor. Coba detail dan download dokumen Legal. Keduanya harus menghasilkan `404 DOCUMENT_NOT_FOUND`, seperti ID dokumen yang tidak ada. Hasil list/search Finance juga harus mengecualikannya.
3. Sebagai Legal Contributor, upload [PDF sintetis v2](contract-v2.pdf) ke endpoint versi dengan key baru dan ubah judul draft. Dengan akun yang hanya berizin melihat v1 published, pastikan detail dan pencarian tetap memakai judul v1.
4. Baca detail v2 setelah perubahan judul. Ambil `latest_version_id` dan `draft_revision` dari respons itu, lalu ajukan keduanya dan tolak sebagai Legal Approver dengan alasan. Unduhan default masih mengembalikan v1.
5. Upload [PDF sintetis v3](contract-v3.pdf) dengan key yang berbeda, ajukan `latest_version_id` dan `draft_revision` v3, lalu setujui. Unduhan default sekarang mengembalikan v3.
6. Periksa riwayat versi, riwayat approval, dan audit dengan izin yang sesuai. Cari dokumen melalui metadata `region=Jakarta`.

Isi `REVISION_KEY` sebelum mengirim revisi dan gunakan kembali jika responsnya hilang.

```bash
curl --fail-with-body \
  -H "Authorization: Bearer $CONTRIBUTOR_TOKEN" \
  -H "Idempotency-Key: $REVISION_KEY" \
  -F 'file=@docs/examples/contract-v2.pdf;type=application/pdf' \
  "$API/documents/$DOCUMENT_ID/versions"
```

Jika file draft salah, unggah revisi baru dengan key baru. Draft lama tetap `DRAFT` di riwayat dan tidak bisa diajukan.

Untuk membuktikan keputusan concurrent aman, uji dua keputusan pada approval pending menggunakan [matriks verifikasi](../ai/verification.md) di lingkungan terisolasi.
