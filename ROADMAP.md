# Roadmap Doxera

Satu-satunya sumber milestone, endpoint per milestone, dan Definition of Done. Setiap milestone menghasilkan sesuatu yang bisa didemokan. ID kasus merujuk ke [rencana uji](docs/testing/test-plan.md).

## Sebelum M01a

- [x] Skema dan proyeksi dirancang dan diuji (`make db-check`).
- [x] Backend storage lokal dipilih: Garage ([ADR-003](docs/adr/0003-object-storage.md)).
- [ ] Verifikasi perintah CLI Garage untuk `init-storage` pada tag yang dipin.

## Milestone

| Milestone | Isi | Demo yang tersedia | Selesai bila |
| --- | --- | --- | --- |
| **M01a** · Fondasi dan jalur dokumen | Config, logger, request ID, graceful shutdown, CI dasar, Compose (`migrate`, `init-storage`, `api`, `seed`), migrasi 000001, seed, login/refresh/logout/`/me`, `GET /departments`, upload v1 tanpa folder, list dasar dan detail, kedua unduhan, audit | Login, upload, cek akses lintas departemen, unduh versi sendiri | OPS-01–05, OPS-07, OPS-08, AUTH-01–03, AUTH-05, AUTH-07, AUTH-11, DOC-01–08, DOC-14, SRCH-01 lulus di CI |
| **M01b** · Approval dan admin | `api/openapi.yaml` untuk semua endpoint M01a dan M01b, direktori approver, submit, tugas, approve, reject, revisi dengan file baru (`SUPERSEDED`), riwayat versi, departemen dan user admin, reset password, limiter login, semaphore hashing | Langkah demo 1–7 di [§20](SYSTEM_DESIGN.md#20-skenario-demo-end-to-end) | AUTH-06, AUTH-08–10, AUTH-12–14, DOC-09, DOC-10, APR-01–06 lulus |
| **M02** · Folder, metadata, cancel | Folder, `folder_id` pada upload, PATCH metadata, revisi `copy_from_version_no`, soft delete, cancel, riwayat approval, audit dokumen dan global, deteksi pemakaian ulang refresh token | Langkah 8, 9, dan 11 | AUTH-04, DOC-11–13, APR-07–09, FLD-01, FLD-02 lulus |
| **M03** · Pencarian dan keandalan | Filter, sort, total, indeks berdasarkan pengukuran, `/metrics`, reconciliation read-only, tes shutdown dengan transfer aktif, tes kontrak OpenAPI | Langkah 10 | SRCH-02–04, OPS-06, OPS-10 lulus, plan dan latensi tercatat |
| **M04** · Rilis | Swagger UI, Postman diturunkan dari spec, `make demo`, `make backup`/`restore-test`, scan image, SBOM, provenance, `cosign`, Dependabot, rilis `v1.0.0` ke GHCR | Seluruh skenario lewat `make demo` | OPS-09 lulus dan Definition of Done terpenuhi |

Batas cakupan portofolio: M01a dan M01b sudah cukup menunjukkan alur inti. M03 dan M04 dapat dipersingkat bila waktu terbatas.

## Endpoint per milestone

| Milestone | Endpoint |
| --- | --- |
| M01a | `POST /auth/login`, `/auth/refresh`, `/auth/logout`, `GET /me`, `GET /departments`, `POST /documents` (tanpa `folder_id`), `GET /documents` (pagination dan scope), `GET /documents/:id`, kedua download, `/health/*` |
| M01b | `GET /users`, `GET /users?eligible_approvers=true`, `POST/PATCH /users`, `POST /users/:id/password-reset`, `POST/PATCH /departments`, `POST /documents/:id/versions` (file), `GET /documents/:id/versions`, `POST /documents/:id/submit`, `GET /approvals/tasks`, approve, reject |
| M02 | `/folders`, `folder_id` pada upload, `PATCH` dan `DELETE /documents/:id`, `copy_from_version_no`, cancel, `GET /documents/:id/approvals`, `GET /documents/:id/audits`, `GET /audit-logs` |
| M03 | Filter dan sort pada `GET /documents`, `/metrics` |
| M04 | Swagger UI |

## Paket kerja

Satu paket per PR. Sebelum mulai, ambil kontrak dari `api/openapi.yaml` (atau [referensi API](docs/reference/api.md) sampai spec ada) dan tentukan urutan lock, rollback, dan audit untuk setiap mutasi.

| Paket | Isi |
| --- | --- |
| M01a / Bootstrap | Config dengan validasi, logger, request ID, Gin, pgxpool, klien S3, DI, graceful shutdown, healthcheck, CI dasar |
| M01a / Skema dan seed | Migrasi 000001 dari `db/schema.sql` dan `db/search.sql`, job `migrate`, `init-storage`, `cmd/seed` |
| M01a / Identitas | Login, refresh, logout, `/me`, middleware auth dengan lookup actor dan sesi |
| M01a / Upload dan unduhan | Upload v1 dengan receipt, list dan detail lewat `visible_documents`, unduhan dengan audit |
| M01b / Kontrak | `api/openapi.yaml` untuk semua endpoint M01a dan M01b, dan `make openapi-check` |
| M01b / Approval dan revisi | Direktori approver, submit, tugas, approve, reject, revisi file, riwayat versi |
| M01b / Admin | Departemen, user, role, reset password, aturan admin terakhir dan pindah departemen, limiter login |
| M02 / Folder dan metadata | Folder, PATCH metadata, revisi salinan, soft delete |
| M02 / Approval lanjutan | Cancel, riwayat approval, audit dokumen dan global, deteksi pemakaian ulang refresh |
| M03 / Pencarian | Filter, sort, total, dataset uji, pengukuran, indeks |
| M03 / Keandalan | Metrik, reconciliation, tes shutdown, tes kontrak |
| M04 / Rilis | Swagger UI, Postman, demo, backup, supply chain, rilis |

## Definition of Done v1.0

- [ ] Semua kasus di [rencana uji](docs/testing/test-plan.md) lulus di CI pada `master`.
- [ ] `api/openapi.yaml`, route Gin, dan Postman sinkron (`make openapi-check`).
- [ ] Controller tidak mengakses DB atau storage langsung, usecase tidak mengimpor Gin, pgx, atau SDK S3.
- [ ] `make dev`, `make seed`, dan `make demo` berjalan dari clone bersih.
- [ ] Batasan dan trade-off tertulis di [SYSTEM_DESIGN §19](SYSTEM_DESIGN.md#19-operasional-dan-batasan) dan [ADR](docs/adr/).

Fitur di luar v1.0 ada di [backlog](docs/post-mvp.md).
