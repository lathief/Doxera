# Alur persetujuan

Versi `DRAFT` dapat diajukan ke satu approver, lalu berubah menjadi `PENDING_APPROVAL`. Request approval menyimpan statusnya sendiri, dengan `PENDING` sebagai status awal. Satu dokumen hanya boleh memiliki satu request pending pada saat yang sama.

## Ajukan draft

Kirim `POST /api/v1/documents/:id/submit` dengan `version_id`, `draft_revision` (integer positif), dan `approver_id` wajib, serta `message` opsional.

```json
{"version_id":"aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa","draft_revision":1,"approver_id":"bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb","message":"Mohon review kontrak."}
```

Pilih UUID approver melalui `GET /api/v1/users?eligible_approvers=true`. Daftar menampilkan ID dan nama user aktif dalam departemen yang sama dengan izin `approvals.review`. Server memeriksa ulang kelayakan saat submit. Pengaju harus memiliki `approvals.submit` dan akses sebagai owner atau authorized editor. Ambil `latest_version_id` dan `draft_revision` dari satu respons draft yang sudah diperiksa. Perubahan file, metadata, atau cancel yang membuka kembali draft membuat pasangan lama menghasilkan `409 VERSION_CONFLICT`. Baca ulang dokumen dan tinjau isinya sebelum submit ulang. Hanya current draft yang dapat diajukan. Draft lama yang sudah tergantikan revisi baru menghasilkan `409 VERSION_CONFLICT`. Pilih approver dari departemen yang sama yang berbeda dari pengaju, owner, dan pembuat versi. Departemen perlu minimal dua approver agar dokumen milik seorang approver tetap bisa ditinjau. Kondisi itu diperiksa kembali saat approve atau reject. Soft delete dan perubahan judul, deskripsi, kategori, atau metadata menghasilkan konflik selama approval pending. Saat submit, sistem membekukan versi itu, termasuk isi dan checksum file. Approver meninjau versi yang dibekukan tersebut.

## Siapa yang melihat approval

Request approval hanya terlihat oleh pengaju, approver yang ditugaskan, manager departemen, dan admin. Pihak lain, termasuk approver lama yang request-nya `CANCELLED` dan viewer, menerima `404 NOT_FOUND`. Pihak yang terlihat tetapi bukan approver yang ditugaskan menerima `403 APPROVAL_NOT_ASSIGNED` saat mencoba approve atau reject.

## Putuskan approval

1. Login sebagai approver yang ditugaskan dan buka `GET /api/v1/approvals/tasks`.
2. Tinjau `review_snapshot` dari task dan unduh file sesuai `version_id` dan nomor versi yang ditugaskan.
3. Kirim `POST /api/v1/approvals/:id/approve` untuk menerbitkan versi.
4. Untuk menolak, kirim `POST /api/v1/approvals/:id/reject` dengan alasan di field `reason`.

```json
{"reason":"Nomor kontrak tidak sesuai."}
```

Approve memperbarui status request, status versi, dan pointer published. Metadata yang tampak pada versi published adalah isi versi yang disetujui, yang tidak berubah sejak submit. Reject menandai versi `REJECTED` dan mempertahankan versi published terakhir. Untuk memperbaiki versi yang ditolak, upload revisi baru. `GET /api/v1/documents/:id/approvals` menunjukkan riwayat sesuai izin.

## Batalkan request pending

Jika approval perlu ditarik atau approver kehilangan akses, pengaju atau pengelola dokumen dengan `approvals.cancel` dan scope yang sesuai dapat mengirim `POST /api/v1/approvals/:id/cancel`.

```json
{"reason":"Approver tidak lagi tersedia."}
```

Request menjadi `CANCELLED`, versi kembali ke `DRAFT` dengan `draft_revision` baru, dan pointer published tetap. Setelah cancel, draft dapat diedit dan diajukan kembali bila diperlukan. Isi draft pada saat dibatalkan tidak diarsipkan terpisah. Audit pengajuan menyimpan `draft_revision` dan checksum file. Alasan cancel dicatat dalam audit.

Jika cancel, approve, atau reject tiba bersamaan, satu transisi dapat berhasil. Pengulangan pada request yang sudah diputuskan menghasilkan `409 APPROVAL_ALREADY_DECIDED`. Setelah timeout, baca status sebelum mengulangi. Lihat [referensi error](../reference/errors.md).
