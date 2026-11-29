# Catatan keputusan

Rangkuman keputusan baseline dari [ADR di desain sistem](../../SYSTEM_DESIGN.md#22-architecture-decision-records-adr). Berkas ini adalah catatan ADR aktif proyek.

| ADR | Keputusan | Konsekuensi |
| --- | --- | --- |
| ADR-001 | Modular monolith dan Clean Architecture | Satu deploy Go dengan batas controller, usecase, dan adapter |
| ADR-002 | PostgreSQL dan pgx | SQL, lock, transaksi, constraint, dan scope query eksplisit |
| ADR-003 | MinIO private bucket | Object immutable. Rollback boleh dikompensasi. Hasil commit tidak pasti mempertahankan object sampai diverifikasi. Repositori upstream MinIO tidak lagi dipelihara dan edisi komunitas hanya berupa source, sehingga server dibangun dari tag yang dipin, tanpa patch keamanan resmi. Risiko ini diterima untuk v1.0. Akses storage lewat port `ObjectStorage` dan SDK S3 agar backend S3-compatible lain dapat menggantikannya. Backend untuk Compose ditetapkan pada paket M01 / Bootstrap dengan kriteria: image resmi yang masih dipelihara, bucket privat, key akses terbatas per bucket, kompatibel dengan SDK S3, dan start tanpa build dari source. Status pemeliharaan kandidat diperiksa saat itu, bukan diasumsikan |
| ADR-004 | Approval satu tahap | Satu approver independen dan satu pending per dokumen. PATCH metadata dan submit memeriksa versi file dan revision draft. Submit membekukan baris versi, yang menjadi sumber isi versi published |
| ADR-005 | PostgreSQL untuk pencarian | Proyeksi current/published untuk detail, filter, dan total. Riwayat mengecek izin per versi. Indeks ditambah setelah pengukuran |
| ADR-006 | Streaming download lewat API | API mengotorisasi unduhan dan menunggu commit audit sebelum mengirim file |
| ADR-007 | Lookup actor dan sesi dari PostgreSQL pada setiap request yang dilindungi | Perubahan role, departemen, status akun, dan logout berlaku seketika tanpa daftar revokasi terpisah. Konsekuensinya JWT tidak lagi stateless penuh: ada satu query tambahan per request dan DB menjadi dependensi autentikasi (`503` tanpa fallback ke claim). Alternatif yang ditolak: token opaque murni (kehilangan klaim standar JWT) dan cache lokal (jendela keusangan). Cache singkat dapat dipertimbangkan setelah pengukuran |
| ADR-008 | Field bisnis dan metadata disimpan per versi, dibekukan sejak `PENDING_APPROVAL` | Proyeksi current/published membaca satu baris `document_versions`, tanpa `CASE` per status, salinan snapshot, atau tabel metadata EAV. Edit draft v2 tidak menyentuh isi v1 published. Pencarian metadata exact-match memakai GIN. Harganya satu salinan isi per versi, isi draft yang dibatalkan tidak diarsipkan terpisah, dan pembekuan dijaga usecase. Alternatif yang ditolak: nilai kerja di `documents` plus `review_snapshot` di approval, karena tiga sumber data membuat proyeksi bercabang dan sulit diindeks |

Setiap request yang dilindungi membaca actor terkini dari PostgreSQL. Penambahan isi dan delete folder berbagi row lock, dengan composite FK untuk scope departemen. Lihat [desain sistem](../../SYSTEM_DESIGN.md).

Bootstrap API menunggu migrasi dan init bucket sukses. Upload create dan revisi menyimpan receipt atomik agar client dapat mengulang hasil yang sama. Kode dibuat server memakai sequence; direktori approver dibatasi pada data minimum dalam departemen actor.

Refresh dan logout berbagi ID sesi dengan urutan lock user → sesi. Nonaktif/reset mencabut semua sesi dan menaikkan versi autentikasi. Cancel approval membuka draft kembali dan mencabut akses yang sebelumnya diberikan oleh assignment itu. Kedua perubahan memiliki skenario race di matriks verifikasi.

Audit mutasi direncanakan sejak M01. Migrator memiliki skema, sedangkan login API memiliki grant eksplisit `INSERT` dan `SELECT` pada audit. Mutasi domain M01, termasuk upload receipt, dan audit commit bersama. Route per-resource memeriksa visibilitas sebelum izin tindakan dan konflik state, sehingga target tersembunyi memiliki respons yang sama dengan target yang hilang.

Keputusan kontrak lain pada baseline v1.0:

- **Password dan sesi:** Argon2id saja, kebijakan 12–128 karakter, reset oleh admin via `POST /users/:id/password-reset` (ganti mandiri di backlog), dan logout langsung efektif lewat pengecekan `sid`. Throttle login di memori per instance dengan kunci IP dan email, tanpa Redis. Konsekuensinya hitungan hilang saat restart dan tidak dibagi antar instance.
- **Seed:** password dari `SEED_ADMIN_PASSWORD` dan `SEED_DEMO_PASSWORD`, tanpa default di repo. Akun demo hanya saat `APP_ENV=development`. Setiap departemen demo punya dua approver agar aturan review independen tidak membuntukan alur.
- **Versi dan draft:** upload revisi diizinkan saat current `DRAFT`. Draft lama tetap `DRAFT`, tidak bisa diajukan, dan tidak ada status baru. Metadata versi yang sudah diputuskan hanya berubah lewat upload file baru.
- **Visibilitas approval:** hanya pengaju, approver yang ditugaskan, manager departemen, dan admin. Selain itu `404`. `403 APPROVAL_NOT_ASSIGNED` hanya untuk pihak terlihat yang bukan approver ditugaskan.
- **Skema:** FK pointer versi `DEFERRABLE INITIALLY DEFERRED` dengan urutan insert tertulis. Scope idempotensi revisi `document:<uuid>` dengan kolom `varchar(64)`. Permission `documents.download` dan `users.read` ditambahkan.
- **Cakupan:** arsip, `GET /roles`, pemindahan folder, dan `POST /me/password` ditunda ke [backlog](../post-mvp.md) agar v1.0 realistis untuk portofolio. Kedalaman folder maksimal 5. Validasi memakai `400` tanpa `422`. Timeout HTTP global read 60s dan write 300s.
- **Pertumbuhan data:** `audit_logs` dan `upload_receipts` hanya bertambah pada v1.0. Retention masuk M07.
- **Metadata per versi (ADR-008):** judul, deskripsi, kategori, dan metadata `jsonb` disimpan pada `document_versions`, beserta `draft_revision`. Tabel `document_metadata` dan kolom `review_snapshot` dihapus. Pencarian metadata memakai containment `@>` (exact-match) dengan indeks GIN. Nama `review_snapshot` tetap dipakai di respons task sebagai isi versi yang dibekukan.
- **Kontrak HTTP:** `api/openapi.yaml` ditulis di M01 sebelum handler dan menjadi sumber utama. Postman diturunkan darinya dan CI memeriksa route terdaftar terhadap spec.
- **Fondasi operasional di M01:** request ID, graceful shutdown, dan CI (lint dengan gosec, race, integration via `testcontainers-go`, `govulncheck`, scan image). `/metrics` di M03.
- **Hardening login dan HTTP:** respons `401` identik dengan hash tiruan untuk email yang tidak ada, semaphore `AUTH_HASH_CONCURRENCY` dengan `503 SERVICE_BUSY`, JWT HS256 saja dengan secret minimal 32 byte, map throttle berbatas, IP dari `TRUSTED_PROXIES` saja, `HTTP_READ_HEADER_TIMEOUT` pendek, dan batas dekompresi DOCX. Claim `jti` dihapus karena tidak dipakai.
- **Container:** user non-root, root filesystem read-only dengan `tmpfs` staging, base image dipin pada digest. Readiness di-cache 5 detik.
- **Tidak diubah:** `Idempotency-Key` tetap wajib dan receipt tetap tidak dipurge, karena melonggarkannya mengubah jaminan retry. Pemisahan `documents.read` dan `documents.download` dipertahankan.

Saat keputusan berubah, dokumentasikan alasan, konsekuensi untuk API/skema/tes, dan tautan ke perubahan blueprint. Simpan bukti eksekusi di [worklog](worklog.md).
