# Referensi API

Ringkasan kontrak HTTP v1.0. Setelah `api/openapi.yaml` dibuat (M01b), spec itu menjadi sumber field dan skema, dan halaman ini hanya memuat aturan lintas endpoint. Permission per endpoint ada di [SYSTEM_DESIGN §13](../../SYSTEM_DESIGN.md#13-rest-api-design), dan pembagian per milestone di [roadmap](../../ROADMAP.md#endpoint-per-milestone).

## Aturan umum

- Prefix `/api/v1`. Route `/health/*` dan `/swagger/*` di root server.
- `Authorization: Bearer <access_token>`. JSON, kecuali upload `multipart/form-data`. ID berupa UUID. Waktu dalam RFC 3339 UTC.
- Setiap respons membawa header `X-Request-ID` dan field `request_id` yang sama. Client boleh mengirim `X-Request-ID` sendiri (maksimal 100 karakter ASCII tercetak).
- Sukses: `{"data": ..., "request_id": "..."}`. Error: lihat [referensi error](errors.md).

## Pagination

Berlaku untuk semua endpoint list: `/documents`, `/documents/:id/versions`, `/documents/:id/approvals`, `/documents/:id/audits`, `/approvals/tasks`, `/users`, `/departments`, `/folders`, `/audit-logs`.

- Query `page` (≥ 1, default 1) dan `limit` (1–100, default 20). Di luar rentang: `400 VALIDATION_ERROR`.
- `page` melebihi jumlah halaman mengembalikan `data: []` dengan `meta` yang benar.
- Respons: `{"data": [...], "meta": {"page", "limit", "total", "total_pages"}, "request_id"}`.

## DTO utama

| DTO | Field |
| --- | --- |
| `TokenPair` (login, refresh) | `access_token`, `access_token_expires_at`, `refresh_token`, `refresh_token_expires_at` |
| `Me` | `id`, `email`, `full_name`, `department` (`id`, `code`, `name`), `roles[]`, `permissions[]` |
| `DocumentSummary` (list) | `id`, `code`, `title`, `category`, `folder_id`, `owner_id`, `latest_version_id`, `latest_version_no`, `latest_status`, `draft_revision` (hanya bila current `DRAFT` terlihat), `has_published`, `created_at` |
| `DocumentDetail` | `DocumentSummary` + `description`, `metadata`, `department_id`, `published_version_no` |
| `Version` | `id`, `version_no`, `status`, `title`, `category`, `original_filename`, `mime_type`, `size_bytes`, `sha256`, `created_by`, `created_at` |
| `ApprovalTask` | `id`, `document_id`, `document_code`, `version_id`, `version_no`, `submitted_by`, `submit_message`, `created_at`, `review_snapshot` (`title`, `description`, `category`, `metadata`, `sha256` dari versi yang dibekukan) |
| `Approval` | `id`, `version_no`, `status`, `approver_id`, `submitted_by`, `submit_message`, `decision_comment`, `decided_by`, `decided_at`, `created_at` |
| `Folder` | `id`, `parent_id`, `name`, `depth`, `created_at`. List berupa daftar datar, client menyusun pohon dari `parent_id` |
| `User` | `id`, `email`, `full_name`, `department_id`, `is_active`, `role_codes[]` |
| `Department` | `id`, `code`, `name` |
| `AuditEntry` | `id`, `actor_id`, `action`, `resource_type`, `resource_id`, `document_id`, `details`, `request_id`, `created_at` |

## Identitas dan admin

| Endpoint | Body | Respons |
| --- | --- | --- |
| `POST /auth/login` | `email`, `password` | `200 TokenPair`. `401 INVALID_CREDENTIALS` identik untuk semua penyebab. `429 LOGIN_RATE_LIMITED`. `503 SERVICE_BUSY` |
| `POST /auth/refresh` | `refresh_token` | `200 TokenPair`. Token lama dipakai lagi setelah 30 detik mencabut sesi |
| `POST /auth/logout` | — | `204`, termasuk bila diulang |
| `GET /me` | — | `200 Me` |
| `GET /departments` | — | `200 Department[]` |
| `POST /departments`, `PATCH /departments/:id` | `code`, `name` | `201`/`200 Department`. `409 DEPARTMENT_CODE_CONFLICT` |
| `GET /users` | query `department_id`, `is_active` | `200 User[]` |
| `GET /users?eligible_approvers=true` | — | `200` berisi `id` dan `full_name` saja. Filter departemen ditolak `400` |
| `POST /users` | `email`, `full_name`, `password`, `department_id`, `role_codes` | `201 User`. `409 EMAIL_ALREADY_EXISTS` |
| `PATCH /users/:id` | `full_name`, `department_id`, `is_active`, `role_codes` (semua opsional) | `200 User`. `409 LAST_ADMIN`, `409 USER_HAS_ACTIVE_WORK` |
| `POST /users/:id/password-reset` | `new_password` | `204`. Semua sesi user dicabut |

## Folder

| Endpoint | Body | Respons |
| --- | --- | --- |
| `GET /folders`, `GET /folders/:id` | — | `200 Folder[]` / `Folder` |
| `POST /folders` | `name`, `parent_id` (opsional) | `201 Folder`. `409 FOLDER_NAME_CONFLICT`. Level 6: `400` |
| `PATCH /folders/:id` | `name` | `200 Folder` |
| `DELETE /folders/:id` | — | `204`. `409 FOLDER_NOT_EMPTY` |

## Dokumen dan versi

| Endpoint | Body | Respons |
| --- | --- | --- |
| `POST /documents` | Header `Idempotency-Key`. Multipart: `file`, `title`, `description`, `category`, `metadata` (teks JSON objek), `folder_id` (M02) | `201 DocumentDetail` |
| `GET /documents` | Query filter: lihat [pencarian](../guides/searching-documents.md) | `200 DocumentSummary[]` |
| `GET /documents/:id` | — | `200 DocumentDetail` |
| `PATCH /documents/:id` | `version_id`, `draft_revision`, lalu `title`, `description`, `category`, `metadata` (opsional, `metadata` mengganti seluruh objek) | `200 DocumentDetail`. `409 VERSION_CONFLICT`, `DOCUMENT_PENDING_APPROVAL`, `INVALID_APPROVAL_STATE` |
| `DELETE /documents/:id` | — | `204`. `409 DOCUMENT_PENDING_APPROVAL` |
| `POST /documents/:id/versions` | Header `Idempotency-Key`. Multipart: `file` atau `copy_from_version_no` (M02), plus field bisnis opsional | `201 DocumentDetail`. `409 DOCUMENT_PENDING_APPROVAL` |
| `GET /documents/:id/versions` | — | `200 Version[]`, hanya versi yang terlihat, urut `version_no` menurun |
| `GET /documents/:id/download` | — | Stream versi published. `409 DOCUMENT_NOT_PUBLISHED` |
| `GET /documents/:id/versions/:versionNo/download` | — | Stream versi tersebut |

**Idempotency-Key:** 1–128 karakter ASCII tercetak tanpa spasi, case-sensitive, per actor dan per operasi (`create` atau dokumen target). Key dan isi sama: `201` dengan hasil awal. Key sama dengan isi berbeda: `409 UPLOAD_IDEMPOTENCY_CONFLICT`. Upload logis baru memakai key baru.

**Unduhan sukses:** `200` dengan `Content-Type` sesuai file, `Content-Disposition: attachment`, `X-Content-Type-Options: nosniff`, dan `ETag` berupa `sha256`.

## Approval

| Endpoint | Body | Respons |
| --- | --- | --- |
| `POST /documents/:id/submit` | `version_id`, `draft_revision`, `approver_id`, `message` (opsional) | `201 Approval`. `409 VERSION_CONFLICT`, `APPROVER_NOT_ELIGIBLE` |
| `GET /approvals/tasks` | query `status` (default `PENDING`) | `200 ApprovalTask[]` milik actor |
| `GET /documents/:id/approvals` | — | `200 Approval[]`, hanya request yang terlihat |
| `POST /approvals/:id/approve` | — | `200 Approval` |
| `POST /approvals/:id/reject` | `reason` (1–1000 karakter) | `200 Approval` |
| `POST /approvals/:id/cancel` | `reason` (1–1000 karakter) | `200 Approval`, versi kembali `DRAFT` |

Keputusan kedua: `409 APPROVAL_ALREADY_DECIDED`. Pihak yang tidak terlihat: `404 NOT_FOUND`. Terlihat tetapi bukan approver yang ditugaskan: `403 APPROVAL_NOT_ASSIGNED`.

## Audit dan operasional

| Endpoint | Respons |
| --- | --- |
| `GET /documents/:id/audits` | `200 AuditEntry[]`, urut terbaru |
| `GET /audit-logs` | `200 AuditEntry[]`. Filter `actor_id`, `action`, `resource_type`, `department_id`, `from`, `to` |
| `GET /health/live` | `200` |
| `GET /health/ready` | `200` atau `503`, body `{"status", "checks": {"database", "schema", "storage"}}` |
