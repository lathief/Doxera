# Worklog Doxera

Catatan kerja berisi bukti yang bisa diperiksa: berkas yang berubah, perintah yang benar-benar dijalankan, hasilnya, dan yang belum diverifikasi. Status proyek: tahap rancangan, belum ada kode.

## Riwayat sebelum baseline

Iterasi awal menyusun paket dokumentasi, kontrak sesi dan cancel approval, audit M01, health probe, batas I/O, dan review independen. Beberapa entri lama juga menyebut kode bootstrap M01 dan hasil tes Go, Compose, serta PostgreSQL. Artefak kode itu tidak ada di repositori, sehingga klaim tersebut tidak dipakai sebagai bukti. Keputusan yang masih berlaku dari iterasi itu tercatat di [catatan keputusan](decisions.md).

## Baseline v1.0: penyelarasan workspace dan cakupan

- **Tujuan** — menyesuaikan dokumen dengan kondisi tanpa kode, menutup celah desain B1–B14, dan menyusun roadmap jalur tipis.
- **Keputusan** — reset password oleh admin saja. Arsip, `GET /roles`, pemindahan folder, dan `POST /me/password` ke backlog. Permission `documents.download` dan `users.read`. Upload revisi saat current `DRAFT`. Visibilitas approval dibatasi. Logout langsung efektif (ADR-007). Throttle login di memori. Seed dari `SEED_*` dengan dua approver per departemen. Argon2id saja, tanpa `422`, kedalaman folder 5. Kolom `upload_scope` `varchar(64)` karena `document:` ditambah UUID berjumlah 45 karakter.
- **Pemeriksaan** — parse JSON Postman, 172 tautan dan anchor tanpa rusak, 34 route Postman cocok dengan `docs/reference/api.md`, dan pencarian nilai usang.

## Review lanjutan: model metadata per versi, fondasi M01, hardening

- **Tujuan** — menerapkan hasil review sebagai senior backend, principal, dan DevOps.
- **Model data (ADR-008)** — judul, deskripsi, kategori, metadata `jsonb`, dan `draft_revision` pindah ke `document_versions`. Tabel `document_metadata`, kolom `review_snapshot`, serta `documents.title/category/description/draft_revision` dihapus. Query proyeksi §12 tidak lagi bercabang per status, dan filter metadata memakai containment `@>` dengan indeks GIN.
- **Milestone** — request ID, graceful shutdown, CI, dan `api/openapi.yaml` pindah ke M01. `/metrics` ke M03. Paket kerja digabung ke `ROADMAP.md`.
- **Hardening** — login `401` identik dengan hash tiruan, semaphore hashing (`503 SERVICE_BUSY`), JWT HS256 dengan secret minimal 32 byte, map throttle berbatas, `TRUSTED_PROXIES`, `HTTP_READ_HEADER_TIMEOUT`, batas dekompresi DOCX, container non-root dengan rootfs read-only, readiness di-cache 5 detik, dan claim `jti` dihapus.
- **Penyederhanaan** — contoh kode Go §14 diganti tabel kontrak port. §21 menjadi panduan pengembangan umum. `docs/ai/implementation-plan.md` digabung ke roadmap, dan `docs/operations/security.md` digabung ke bagian keamanan operasional di deployment. Kedua berkas dihapus.
- **Berkas yang berubah** — `SYSTEM_DESIGN.md`, `ROADMAP.md`, `README.md`, `AGENTS.md`, `CHANGELOG.md`, `CONTRIBUTING.md`, `SECURITY.md`, `.env.example`, `docs/README.md`, `docs/post-mvp.md`, `docs/getting-started/quickstart.md`, `docs/guides/{approval-workflow,document-versioning,folders-and-metadata,searching-documents}.md`, `docs/reference/{api,configuration,database,errors}.md`, `docs/operations/deployment.md`, `docs/ai/{decisions,verification,worklog}.md`, dan `docs/postman/Doxera.postman_collection.json`. Dihapus: `docs/ai/implementation-plan.md` dan `docs/operations/security.md`.
- **Uji PostgreSQL** — DDL §7.3 dan query §12 disalin apa adanya dari `SYSTEM_DESIGN.md`, lalu dijalankan di container `postgres:18` sementara (dihapus setelahnya). DDL terpasang tanpa error dan membuat 13 tabel. Hasil kasus:
  - Dokumen, versi pertama, dan pointer commit dalam satu transaksi berkat FK yang ditunda.
  - Pointer ke versi milik dokumen lain ditolak saat `COMMIT`, tanpa baris tersisa.
  - `metadata` berupa array ditolak oleh CHECK, dan scope `document:<uuid>` (45 karakter) muat.
  - Viewer melihat v1 `APPROVED` "Contract A" tanpa `draft_revision`, sedangkan owner melihat v2 `DRAFT` "Contract B (draft)" dengan `draft_revision` 1.
  - Departemen lain mendapat 0 baris.
  - Metadata `region=Jakarta` cocok untuk viewer. `region=Bandung`, yang hanya ada di draft, tidak cocok untuk viewer tetapi cocok untuk owner. Pencarian judul draft juga hanya cocok untuk owner.
  - Approver yang ditugaskan melihat v2 `PENDING_APPROVAL`. Setelah request `CANCELLED`, ia kembali melihat v1.
  - Request `PENDING` kedua ditolak indeks unik.
  - `EXPLAIN` menunjukkan `Bitmap Index Scan on idx_versions_metadata` untuk containment. Untuk tabel kecil ini, seqscan dimatikan agar indeks terpakai.
- **Pemeriksaan dokumen** — lihat entri pemeriksaan di bawah.
- **Belum diverifikasi** — belum ada kode Go, CI, atau Compose. Pembekuan versi sejak `PENDING_APPROVAL` dijaga usecase dan belum diuji. Performa query belum diukur pada data representatif. Backend S3 untuk Compose belum dipilih, dan status pemeliharaannya diperiksa saat paket M01 / Bootstrap. PDF contoh tidak dibuka.
- **Berikutnya** — [M01 / Bootstrap](../../ROADMAP.md#paket-kerja): pilih backend S3, tulis `api/openapi.yaml` untuk endpoint M01, siapkan CI, lalu migrasi 000001 dari DDL §7.3.
