# Referensi API HTTP

> Kontrak rancangan v1.0 berdasarkan [REST API Design](../../SYSTEM_DESIGN.md#13-rest-api-design). Belum ada implementasi. Kontrak HTTP utama akan berupa `api/openapi.yaml`, ditulis di M01 sebelum handler. Sampai berkas itu ada, halaman ini adalah rujukan. Setelahnya, halaman ini menjadi ringkasan naratif dan aturan lintas endpoint, sedangkan field dan skema mengikuti spec. Pembagian endpoint per milestone ada di [§13.5.1](../../SYSTEM_DESIGN.md#1351-pembagian-endpoint-per-milestone).

Endpoint bisnis menggunakan prefix `/api/v1`. Panduan ini memakai `/health/live`, `/health/ready`, dan `/swagger/index.html` pada root server sebagai konvensi untuk route operasional. Semua route masih target rancangan.

Kirim `Authorization: Bearer <access_token>` untuk endpoint terproteksi. Gunakan `application/json` untuk body JSON dan `multipart/form-data` untuk upload. ID resource memakai UUID. `:versionNo` adalah nomor versi positif pada dokumen terkait.

## Identitas dan direktori

| Metode | Path relatif ke `/api/v1` | Kontrak |
| --- | --- | --- |
| POST | `/auth/login` | Email dan password. Email tidak ada, password salah, dan akun nonaktif memberi `401 INVALID_CREDENTIALS` yang identik. Gagal berulang untuk kombinasi IP dan email memberi `429 LOGIN_RATE_LIMITED`. Antrean hashing penuh memberi `503 SERVICE_BUSY` |
| POST | `/auth/refresh` | Refresh session valid dan rotasi token |
| POST | `/auth/logout` | Cabut sesi `sid` dari access JWT bearer. Body kosong, respons `204` |
| GET | `/me` | Profil actor yang terautentikasi |
| GET | `/departments` | Daftar departemen untuk user terautentikasi |
| GET | `/users` | Daftar user dengan filter departemen melalui `users.read` |
| GET | `/users?eligible_approvers=true` | Dengan `approvals.submit`, daftar approver aktif satu departemen. Hanya `id` dan `full_name` |
| POST | `/users` | Buat user dengan `users.manage` |
| PATCH | `/users/:id` | Ubah user, status atau role dengan `users.manage` |
| POST | `/users/:id/password-reset` | Admin menetapkan password baru dengan body `{"new_password": "..."}`. Respons `204`. Mencabut semua sesi dan menolak JWT lama |

Role v1.0 berasal dari seed dan ditetapkan lewat `role_codes`. `GET /roles` dan ganti password oleh user sendiri (`POST /me/password`) ada di [backlog](../post-mvp.md). Password minimal 12 dan maksimal 128 karakter dan tidak boleh sama dengan email.

Mode `eligible_approvers` memakai departemen actor dan mengecualikan actor sendiri. Filter departemen dari client ditolak. Daftar berpaginasi dan berurutan menurut nama lalu ID. Daftar bersifat umum per departemen. Saat submit, server memeriksa kandidat terhadap owner dan pembuat versi dokumen.

Refresh mengganti hash pada row sesi yang sama. Logout berulang aman dan tetap terbatas pada satu sesi. Setelah logout, access token dari sesi itu ditolak `401` pada request berikutnya. Nonaktifkan akun atau reset password mencabut semua refresh session dan membuat JWT lama ditolak, termasuk setelah reaktivasi. Lihat [autentikasi](../guides/authentication.md) untuk rotasi dan cakupan hak akses. DTO pengelolaan user dan field filter direktori perlu dikonfirmasi saat implementasi.

## Folder

| Metode | Path | Kontrak |
| --- | --- | --- |
| GET | `/folders` | Daftar atau tree folder dalam scope |
| POST | `/folders` | Buat folder |
| GET | `/folders/:id` | Detail folder yang terlihat |
| PATCH | `/folders/:id` | Ubah nama folder. Pemindahan folder (`parent_id`) ada di [backlog](../post-mvp.md) |
| DELETE | `/folders/:id` | Soft delete folder kosong. Folder berisi mengembalikan `409 FOLDER_NOT_EMPTY` |

Kedalaman folder maksimal 5 level. Membuat subfolder di level 5 memberi `400 VALIDATION_ERROR`. Endpoint folder tersedia mulai M02. Pada M01, upload tidak menerima `folder_id`.

## Dokumen dan versi

| Metode | Path | Kontrak |
| --- | --- | --- |
| POST | `/documents` | Buat dokumen dan draft v1, multipart dengan `Idempotency-Key` wajib |
| GET | `/documents` | List, search, filter, dan pagination dalam scope |
| GET | `/documents/:id` | Detail serta informasi current dan published sesuai izin |
| PATCH | `/documents/:id` | Ubah title, description, category, dan metadata pada baris versi current `DRAFT` dengan `version_id` dan `draft_revision` wajib. Pasangan stale menghasilkan `409 VERSION_CONFLICT`. Current pending menghasilkan `409 DOCUMENT_PENDING_APPROVAL`. Current terminal menghasilkan `409 INVALID_APPROVAL_STATE` |
| DELETE | `/documents/:id` | Soft delete. Approval pending menghasilkan `409 DOCUMENT_PENDING_APPROVAL` |
| POST | `/documents/:id/versions` | Tambah file revisi, multipart dengan `Idempotency-Key` wajib. Diizinkan saat current `DRAFT`, `APPROVED`, atau `REJECTED`. Current `PENDING_APPROVAL` memberi `409 DOCUMENT_PENDING_APPROVAL` |
| GET | `/documents/:id/versions` | Riwayat versi yang boleh dilihat actor |
| GET | `/documents/:id/download` | Streaming versi published. Memerlukan `documents.download`. `409 DOCUMENT_NOT_PUBLISHED` jika actor berizin tetapi belum ada versi published |
| GET | `/documents/:id/versions/:versionNo/download` | Streaming versi tertentu sesuai izin. Memerlukan `documents.download` dan izin melihat versi itu |

`POST /documents` menerima `file`, `title`, `description`, `folder_id` opsional, `category`, dan `metadata` sebagai teks JSON berupa objek dengan value string (maksimal 20 key, key 80 karakter, value 500 karakter). `POST /documents/:id/versions` menerima `file` dan boleh menyertakan field yang sama. Field yang tidak dikirim disalin dari versi current. Setiap versi menyimpan judul dan metadata sendiri. Lihat [folder dan metadata](../guides/folders-and-metadata.md) serta [filter pencarian](../guides/searching-documents.md).

Upload awal membuat kode seperti `DOX-000001` di server. Kode tetap pada revisi. Draft lama yang tergantikan revisi baru tetap `DRAFT` di riwayat dan tidak dapat diajukan. Untuk kedua endpoint upload, gunakan `Idempotency-Key` 1–128 karakter ASCII tercetak tanpa spasi. Scope key adalah actor dan `create` atau `document:<uuid>`. Batas file dan seluruh body multipart berlaku terpisah. Slot upload penuh menghasilkan `429 UPLOAD_CAPACITY_EXCEEDED`. Key dibandingkan secara case-sensitive per actor dan scope operasi. Ulangi key dan isi yang sama untuk mendapat `201` dengan hasil awal. Key yang sama dengan isi berbeda menghasilkan `409 UPLOAD_IDEMPOTENCY_CONFLICT`. Validasi akses terkini tetap berlaku saat retry.

## Persetujuan

| Metode | Path | Kontrak |
| --- | --- | --- |
| POST | `/documents/:id/submit` | Ajukan current draft memakai `version_id`, `draft_revision`, `approver_id`, dan `message` opsional |
| GET | `/approvals/tasks` | Daftar tugas yang ditugaskan kepada actor, beserta `version_id`, `version_no`, dan `review_snapshot` sesuai izin. `review_snapshot` adalah judul, deskripsi, kategori, metadata, dan `sha256` dari versi yang ditinjau, yang dibekukan sejak submit |
| GET | `/documents/:id/approvals` | Riwayat persetujuan dokumen. Hanya request yang terlihat oleh actor |
| POST | `/approvals/:id/approve` | Putuskan request pending dengan approve |
| POST | `/approvals/:id/reject` | Putuskan request pending dengan `reason` |
| POST | `/approvals/:id/cancel` | Dengan `approvals.cancel` dan scope yang sesuai, batalkan request pending dengan `reason` |

Submit wajib menyertakan `version_id` dari `latest_version_id` dan `draft_revision` dari respons draft yang sama. Ketika salah satu sudah berubah, baca ulang isi draft setelah `409 VERSION_CONFLICT` sebelum mengirim ulang. Pengaju, owner dokumen, dan pembuat versi dikecualikan pada submit, approve, dan reject. State selain `DRAFT` tetap mengikuti aturan approval. Field HTTP `reason` dipakai sebagai alasan penolakan. Model database menyimpan komentar pada `approval_requests.comment`. Cancel sukses memberi `200`, menandai request `CANCELLED`, mengembalikan version ke `DRAFT`, dan mempertahankan versi published. Alasan cancel dicatat pada audit. Request approval hanya terlihat oleh pengaju, approver yang ditugaskan, manager departemen, dan admin. Pihak lain, termasuk approver lama yang request-nya `CANCELLED`, menerima `404 NOT_FOUND`. `403 APPROVAL_NOT_ASSIGNED` hanya untuk pihak yang terlihat tetapi bukan approver yang ditugaskan.

## Audit dan route operasional

| Metode | Path | Kontrak |
| --- | --- | --- |
| GET | `/api/v1/documents/:id/audits` | Audit dokumen dengan izin khusus |
| GET | `/api/v1/audit-logs` | Audit lintas dokumen untuk admin. Berpaginasi (`page`, `limit` maksimum 100) dengan filter `actor_id`, `action`, `resource_type`, `from`, `to`. Urutan `created_at DESC, id DESC`. Endpoint audit dokumen memakai pagination yang sama |
| GET | `/health/live` | Liveness proses |
| GET | `/health/ready` | Readiness PostgreSQL dan MinIO. Hasil di-cache 5 detik. Turun ke `503` saat shutdown |
| GET | `/swagger/index.html` | Swagger UI dari `api/openapi.yaml` bila diizinkan |
| GET | `/metrics` | Metrik Prometheus (M03). Hanya dari jaringan internal |

## Respons

Contoh dokumen baru dengan status `201 Created`.

```json
{
  "data": {
    "id": "2d3c0e74-a4d3-4286-a89d-01fba9a72b15",
    "code": "DOX-000001",
    "title": "Vendor Contract 2026",
    "latest_version_id": "3fb70443-8a54-4e65-b8b9-2fb4be9d4211",
    "latest_version_no": 1,
    "latest_status": "DRAFT",
    "draft_revision": 1,
    "published_version_no": null
  },
  "request_id": "req-example"
}
```

Setiap respons memuat `request_id` dan header `X-Request-ID` yang sama, sejak M01. Client boleh mengirim `X-Request-ID` sendiri (maksimal 100 karakter ASCII tercetak), selain itu server membuatnya. Pada list dan detail, `latest_version_id`, `latest_version_no`, dan `latest_status` memilih current jika actor boleh melihatnya, lalu published sebagai fallback. `draft_revision` hanya disertakan jika proyeksi menampilkan current draft, termasuk respons upload dan PATCH draft. Judul, deskripsi, kategori, dan metadata selalu berasal dari versi yang diproyeksikan. Versi yang sudah diajukan tidak berubah sejak submit, sehingga viewer melihat isi versi published yang sama dengan yang disetujui, meskipun draft revisi sedang diedit. Riwayat dan unduhan versi spesifik mengecek izin per versi dalam scope dokumen aktif. Assigned approver historis masih dapat melihat versi yang ditugaskan dan berizin meski proyeksi detail kosong. List paginated memakai `data` sebagai array dan `meta` berisi `page`, `limit`, `total`, dan `total_pages`. Respons `204` untuk soft delete atau logout tidak memiliki body. Download sukses menunggu commit `DOCUMENT_DOWNLOAD_STARTED` setelah pembacaan awal. Audit gagal atau hasil commit belum pasti menghasilkan `503 AUDIT_UNAVAILABLE` tanpa byte file. Setelah commit, API mengirim file melalui stream dengan `Content-Type` sesuai file dan `Content-Disposition: attachment`. Resource tidak ada atau tidak terlihat menghasilkan `404`. Tindakan terlarang pada resource yang terlihat menghasilkan `403`. Lihat [referensi error](errors.md) untuk envelope kegagalan dan urutan pemeriksaan.
