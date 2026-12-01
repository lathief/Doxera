# Error HTTP

```json
{
  "error": { "code": "APPROVAL_ALREADY_DECIDED", "message": "Approval request has already been processed.", "details": null },
  "request_id": "req-example"
}
```

Gunakan status HTTP dan `error.code` untuk logika client, bukan `message`. Sertakan `request_id` saat melapor.

## Urutan pemeriksaan

1. Autentikasi dan format input (`401`, `400`).
2. Visibilitas resource: tidak ada atau tidak terlihat menghasilkan `404` dengan code, message, dan details identik.
3. Izin tindakan pada resource yang terlihat (`403`).
4. State resource (`409`).

## Kode

| HTTP | Kode | Kapan | Tindakan client |
| --- | --- | --- | --- |
| 400 | `VALIDATION_ERROR` | Format, parameter, pagination di luar rentang, kebijakan password, kedalaman folder, alasan kosong, `Idempotency-Key` invalid | Perbaiki input |
| 401 | `INVALID_CREDENTIALS` | Login gagal, identik untuk email tidak ada, password salah, dan akun nonaktif | Periksa kredensial |
| 401 | `UNAUTHORIZED` | Token hilang, invalid, kedaluwarsa, atau sesinya dicabut | Refresh sekali, lalu login ulang |
| 403 | `FORBIDDEN` | Resource terlihat tetapi permission kurang. Pada route tanpa resource ID: permission route kurang | Gunakan akun berizin |
| 403 | `APPROVAL_NOT_ASSIGNED` | Approval terlihat tetapi actor bukan approver yang ditugaskan | — |
| 404 | `DOCUMENT_NOT_FOUND` | Dokumen atau versi tidak ada atau tidak terlihat | Periksa ID dan scope |
| 404 | `NOT_FOUND` | Resource lain (approval, folder, user, departemen) tidak ada atau tidak terlihat | Periksa ID dan scope |
| 409 | `VERSION_CONFLICT` | `version_id` atau `draft_revision` tidak lagi cocok dengan current draft | Baca ulang detail, tinjau, kirim ulang |
| 409 | `DOCUMENT_PENDING_APPROVAL` | Edit, revisi, atau hapus saat ada approval pending | Tunggu keputusan atau cancel |
| 409 | `INVALID_APPROVAL_STATE` | PATCH pada versi yang sudah diputuskan | Buat revisi |
| 409 | `DOCUMENT_NOT_PUBLISHED` | Unduhan default sebelum ada versi published | Unduh versi tertentu |
| 409 | `APPROVAL_ALREADY_DECIDED` | Keputusan atau cancel pada request yang sudah selesai | Baca status terbaru |
| 409 | `APPROVER_NOT_ELIGIBLE` | Approver nonaktif, lintas departemen, tanpa izin review, atau pengaju/owner/pembuat versi | Pilih dari direktori approver |
| 409 | `FOLDER_NOT_EMPTY`, `FOLDER_NAME_CONFLICT` | Folder berisi, atau nama sibling sudah dipakai | — |
| 409 | `EMAIL_ALREADY_EXISTS`, `DEPARTMENT_CODE_CONFLICT` | Duplikat | — |
| 409 | `LAST_ADMIN` | Menonaktifkan diri sendiri atau mencabut admin aktif terakhir | — |
| 409 | `USER_HAS_ACTIVE_WORK` | Pindah departemen saat user masih punya dokumen aktif atau tugas pending | Alihkan pekerjaan dulu |
| 409 | `UPLOAD_IDEMPOTENCY_CONFLICT` | Key yang sama dengan isi berbeda | Gunakan key baru |
| 413 | `FILE_TOO_LARGE` | Batas file atau body multipart | Kurangi ukuran |
| 415 | `UNSUPPORTED_FILE_TYPE` | Tipe tidak diizinkan, isi tidak cocok, atau DOCX melewati batas dekompresi | — |
| 429 | `LOGIN_RATE_LIMITED` | Batas login per IP, IP + email, atau email | Tunggu hingga 15 menit |
| 429 | `UPLOAD_CAPACITY_EXCEEDED` | Slot staging penuh | Ulangi dengan key dan isi yang sama |
| 500 | `INTERNAL_ERROR` | Kegagalan tak terduga | Catat `request_id`, baca state sebelum mengulang mutasi |
| 503 | `SERVICE_UNAVAILABLE` | Database tidak bisa dihubungi atau sedang shutdown | Ulangi nanti |
| 503 | `SERVICE_BUSY` | Antrean hashing login penuh | Ulangi login sebentar lagi |
| 503 | `STORAGE_UNAVAILABLE` | Storage gagal, termasuk baca awal unduhan | Ulangi nanti |
| 503 | `AUDIT_UNAVAILABLE` | Audit unduhan gagal atau belum terkonfirmasi | Ulangi unduhan |
| 503 | `UPLOAD_COMMIT_UNKNOWN` | Hasil commit upload belum pasti | Ulangi dengan key dan isi yang sama |
