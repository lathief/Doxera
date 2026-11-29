# Error HTTP

Dokumen ini mengikuti status dan error code rancangan v1.0. Gunakan HTTP status dan `error.code` untuk logika client. Sertakan `request_id` saat meminta bantuan.

```json
{
  "error": {
    "code": "APPROVAL_ALREADY_DECIDED",
    "message": "Approval request has already been processed.",
    "details": null
  },
  "request_id": "req-example"
}
```

| HTTP | Kode atau kondisi | Tindakan client |
| --- | --- | --- |
| `400` | `VALIDATION_ERROR` pada format request, parameter, key upload yang hilang atau invalid, alasan reject/cancel, kebijakan password, atau kedalaman folder lebih dari 5. Doxera tidak memakai `422` | Perbaiki input |
| `401` | `INVALID_CREDENTIALS` (identik untuk email tidak ada, password salah, dan akun nonaktif), token hilang, invalid, kedaluwarsa, sesi `sid` dicabut (termasuk setelah logout), atau akun nonaktif | Refresh bila sesi masih berlaku. Login ulang setelah logout, reaktivasi, atau reset password |
| `403` | `FORBIDDEN` atau `APPROVAL_NOT_ASSIGNED` jika resource terlihat tetapi tindakan tidak diizinkan, misalnya tanpa `documents.download` | Gunakan akun dengan izin dan scope yang sesuai |
| `404` | `DOCUMENT_NOT_FOUND` pada dokumen/versi yang tidak ada atau tidak terlihat. Route per-resource lainnya, termasuk approval yang tidak terlihat bagi actor, memakai `NOT_FOUND` | Periksa ID dan scope |
| `409` | `VERSION_CONFLICT` mencakup `version_id` atau `draft_revision` stale saat PATCH metadata atau submit, termasuk submit pada draft lama yang sudah tergantikan revisi baru. Kode lain mencakup `DOCUMENT_NOT_PUBLISHED`, `DOCUMENT_PENDING_APPROVAL`, `APPROVAL_ALREADY_DECIDED`, `INVALID_APPROVAL_STATE`, `FOLDER_NOT_EMPTY`, `UPLOAD_IDEMPOTENCY_CONFLICT` | Baca ulang state sebelum memutuskan tindakan |
| `413` | `FILE_TOO_LARGE` untuk batas file atau seluruh body multipart | Kurangi file atau field multipart |
| `415` | `UNSUPPORTED_FILE_TYPE`, termasuk DOCX yang melampaui batas dekompresi atau jumlah entri | Gunakan tipe file yang diizinkan dan konten yang cocok |
| `429` | `UPLOAD_CAPACITY_EXCEEDED` jika slot staging penuh, atau `LOGIN_RATE_LIMITED` setelah login gagal berulang | Untuk upload, tunggu kapasitas dan ulangi dengan key dan isi yang sama. Untuk login, tunggu jendela `LOGIN_WINDOW` berakhir |
| `500` | Kegagalan internal | Catat request ID dan periksa state sebelum mengulang mutasi |
| `503` | Dependensi belum siap, `STORAGE_UNAVAILABLE` termasuk gagal baca awal download, `AUDIT_UNAVAILABLE` ketika audit unduhan belum terkonfirmasi, `UPLOAD_COMMIT_UNKNOWN` ketika hasil commit belum diketahui, atau `SERVICE_BUSY` ketika antrean hashing password penuh | Periksa readiness dan hasil request sebelumnya. Untuk `SERVICE_BUSY`, ulangi login sebentar lagi |

## Urutan pemeriksaan akses dan state

Periksa visibilitas target sebelum izin tindakan dan state. Gunakan code, message, dan details yang sama untuk resource yang tidak ada atau tidak terlihat. Approval hanya terlihat oleh pengaju, approver yang ditugaskan, manager departemen, dan admin. Pihak lain mendapat `404 NOT_FOUND`. `request_id` tetap unik per request. Jika actor boleh melihat target tetapi tindakan dilarang, gunakan `403`. Route tanpa resource ID mengembalikan `403` jika permission route kurang. Pada unduhan default, kembalikan `409 DOCUMENT_NOT_PUBLISHED` hanya jika dokumen terlihat, izin unduh terpenuhi, dan versi published belum ada. Kegagalan baca awal object setelah otorisasi menghasilkan `503 STORAGE_UNAVAILABLE`. Kegagalan menyimpan audit atau konfirmasi commit belum tersedia menghasilkan `503 AUDIT_UNAVAILABLE` tanpa byte file.

## Mengulang mutasi

Setelah `UPLOAD_COMMIT_UNKNOWN` atau timeout saat upload, ulangi request dengan `Idempotency-Key`, file, dan field yang sama. Gunakan `request_id` untuk korelasi ketika meminta bantuan. Untuk `UPLOAD_IDEMPOTENCY_CONFLICT`, periksa operasi yang sebelumnya memakai key itu. Untuk keputusan approval yang responsnya hilang, baca ulang approval atau daftar task. Approve, reject, atau cancel setelah request sudah diputuskan menghasilkan `409 APPROVAL_ALREADY_DECIDED`. Refresh dari sesi yang sudah dicabut menghasilkan `401`.
