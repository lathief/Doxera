# Alur persetujuan

## Mengajukan draft

1. Pilih approver dari `GET /api/v1/users?eligible_approvers=true`. Daftar berisi reviewer aktif di departemen Anda.
2. Baca detail dokumen, lalu ambil `latest_version_id` dan `draft_revision` dari respons yang sama.
3. Kirim `POST /api/v1/documents/:id/submit`:

```json
{"version_id":"aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa","draft_revision":1,"approver_id":"bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb","message":"Mohon review kontrak."}
```

- Approver tidak boleh Anda sendiri, owner dokumen, atau pembuat versi. Bila tidak memenuhi syarat: `409 APPROVER_NOT_ELIGIBLE`.
- Bila draft berubah sejak Anda membacanya: `409 VERSION_CONFLICT`. Baca ulang dan tinjau isinya sebelum mengajukan lagi.
- Setelah diajukan, versi membeku. File, judul, dan metadata tidak bisa diubah sampai diputuskan atau dibatalkan.

## Meninjau

1. Login sebagai approver dan buka `GET /api/v1/approvals/tasks`. Setiap task memuat `review_snapshot`, yaitu isi versi yang dibekukan.
2. Unduh file versi itu lewat `GET /api/v1/documents/:id/versions/:versionNo/download`.
3. Setujui dengan `POST /api/v1/approvals/:id/approve`, atau tolak dengan `POST /api/v1/approvals/:id/reject` dan `{"reason":"Nomor kontrak tidak sesuai."}`.

- Approve menjadikan versi itu versi published.
- Reject mempertahankan versi published sebelumnya. Perbaiki dengan revisi baru. Bila hanya metadata yang salah, revisi dengan `copy_from_version_no` tanpa mengunggah ulang.

## Membatalkan

Pengaju, manager departemen, atau admin dapat membatalkan pengajuan yang masih pending, misalnya saat approver cuti:

```json
{"reason":"Approver tidak tersedia."}
```

Versi kembali `DRAFT` dengan `draft_revision` baru dan bisa diajukan ke approver lain. Approver lama kehilangan akses ke draft.

## Siapa yang melihat pengajuan

Pengaju, approver yang ditugaskan, manager departemen, dan admin. Pihak lain mendapat `404`. Pihak yang melihat tetapi bukan approver yang ditugaskan mendapat `403 APPROVAL_NOT_ASSIGNED` saat mencoba memutuskan. Keputusan kedua pada pengajuan yang sama menghasilkan `409 APPROVAL_ALREADY_DECIDED`.
