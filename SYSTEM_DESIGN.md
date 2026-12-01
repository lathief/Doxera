# Desain Sistem Doxera

> **Versi:** 1.0 (baseline desain) · **Status:** belum ada kode, lihat [roadmap](ROADMAP.md)
> **Stack:** Go, Gin, PostgreSQL 18 (pgx), object storage kompatibel S3 (Garage untuk lokal)
> **Arsitektur:** modular monolith, controller → usecase → repository/port

Skema dan query proyeksi tidak ditulis ulang di sini. Sumber tunggalnya ada di [`db/schema.sql`](db/schema.sql) dan [`db/search.sql`](db/search.sql), dan keduanya diuji oleh [`db/design-checks.sql`](db/design-checks.sql). Keputusan arsitektur ada di [`docs/adr/`](docs/adr/).

---

## 1. Ringkasan

Doxera adalah backend untuk menyimpan, mencari, dan menyetujui dokumen internal perusahaan. Setiap dokumen dimiliki satu departemen, punya riwayat versi yang tidak bisa ditimpa, dan setiap perubahan penting tercatat di audit. Versi baru harus disetujui approver independen sebelum menjadi versi resmi, sementara versi resmi sebelumnya tetap bisa diunduh.

**Masalah yang diselesaikan:**

1. Dokumen tersebar dan sulit diaudit.
2. Tidak jelas versi mana yang resmi.
3. Akses lintas departemen tanpa izin.
4. Approval lewat chat atau email tanpa status dan jejak keputusan.
5. Dokumen sulit dicari berdasarkan metadata.

### 1.1 Persona

| Persona | Role | Kebutuhan utama |
|---|---|---|
| Rina, staf Legal | `CONTRIBUTOR` | Mengunggah kontrak, mengajukan ke approver, mengunggah revisi setelah ditolak |
| Sari, reviewer Legal | `APPROVER` | Melihat tugas yang ditugaskan, meninjau isi versi yang dibekukan, menyetujui atau menolak dengan alasan |
| Budi, manager Legal | `DEPT_MANAGER` | Mengelola folder dan dokumen departemen, membatalkan pengajuan yang macet, meninjau bila ditugaskan |
| Dewi, staf Legal | `VIEWER` | Mencari dan mengunduh versi resmi tanpa melihat draft |
| Admin TI | `SYSTEM_ADMIN` | Mengelola departemen, user, role, dan membaca audit lintas departemen |

### 1.2 Cakupan v1.0

- Autentikasi: login, refresh, logout, profil.
- Otorisasi: RBAC berbasis permission dan scope departemen per resource.
- Departemen dan user: dikelola admin, termasuk nonaktifkan dan reset password.
- Folder: buat, daftar, ganti nama, soft delete. Kedalaman maksimal 5.
- Dokumen dan versi: upload, revisi (dengan file baru atau salinan file versi lama), edit metadata draft, unduh, riwayat, soft delete.
- Approval satu tahap: submit, approve, reject, cancel, daftar tugas.
- Pencarian: judul, kode, kategori, metadata, status, folder, owner; pagination.
- Audit transaksional untuk setiap mutasi dan unduhan.
- Kontrak HTTP di `api/openapi.yaml`, CI, Docker Compose.

### 1.3 Di luar v1.0

- Microservices, API gateway, Elasticsearch, OCR, tanda tangan digital, multi-tenant, approval multi-tahap, tautan publik, kolaborasi real-time, Kubernetes, HA.
- Notifikasi. Approver membaca `GET /approvals/tasks` sendiri atau lewat klien. Notifikasi email ada di M05.
- Ganti password oleh user sendiri, arsip dokumen, pemindahan folder, `GET /roles`, transfer kepemilikan dokumen. Lihat [backlog](docs/post-mvp.md).

### 1.4 Asumsi

- Satu instalasi untuk satu organisasi dengan beberapa departemen.
- Setiap user punya satu departemen. Hanya actor dengan `scope.all_departments` yang melihat lintas departemen.
- Dokumen tidak dibagikan lintas departemen.
- Satu approval pending per dokumen dan satu approver per pengajuan.
- File tidak pernah ditimpa. Setiap versi adalah object baru.

---

## 2. Tujuan dan Kebutuhan Non-Fungsional

### 2.1 Kebutuhan fungsional

| ID | Kebutuhan | Kriteria penerimaan |
|---|---|---|
| FR-01 | Login | Kredensial valid mendapat access token dan refresh token |
| FR-02 | Scope departemen | User tidak bisa membaca atau mengubah dokumen departemen lain |
| FR-03 | Upload | File tersimpan privat dan metadata konsisten di PostgreSQL |
| FR-04 | Versioning | Nomor versi berurutan, file versi lama tidak berubah |
| FR-05 | Approval | Submit → approve/reject dengan transisi dan otorisasi valid |
| FR-06 | Versi resmi | Selama revisi berjalan, versi approved terakhir tetap bisa diunduh |
| FR-07 | Pencarian | Filter judul, kode, folder, departemen (admin), status, metadata |
| FR-08 | Audit | Semua mutasi dan unduhan tercatat |
| FR-09 | Kontrak API | `api/openapi.yaml` sinkron dengan route yang terdaftar |
| FR-10 | Testing | Aturan bisnis kritis terlindungi unit, integration, dan concurrency test |

### 2.2 Target non-fungsional

Target engineering, bukan klaim benchmark.

| Area | Target v1 |
|---|---|
| Menjalankan lokal | Docker Compose + `make`. Windows memakai Git Bash atau WSL |
| Ukuran file | Default maksimum 25 MiB, dapat dikonfigurasi |
| Tipe file | PDF, JPG/JPEG, PNG, DOCX (allowlist + pemeriksaan konten) |
| Konsistensi | Mutasi dan audit dalam satu transaksi PostgreSQL. Invarian versi dijaga constraint dan trigger |
| Keamanan | Bucket privat, JWT pendek, rotasi refresh token dengan deteksi pemakaian ulang, Argon2id, otorisasi per resource |
| Performa | Dataset uji 100.000 dokumen, 5 departemen, rata-rata 3 versi. Target p95 list dan total < 200 ms di mesin pengembang |
| Observability | Request ID, log JSON, liveness dan readiness, metrik Prometheus (M03) |
| Keandalan | Tidak ada overwrite diam-diam atau keputusan ganda |
| Portabilitas | Adapter storage memakai API S3, backend dapat diganti |

---

## 3. Technology Stack

| Layer | Pilihan | Alasan |
|---|---|---|
| Bahasa | Go, versi dipin di `go.mod` (`go` + `toolchain`) | Tooling dan concurrency kuat |
| HTTP | Gin | Routing, middleware, binding |
| Database | PostgreSQL 18 | Transaksi, FK, constraint trigger, JSONB, GIN |
| Driver | pgx v5 / pgxpool | SQL dan transaksi eksplisit |
| Migrasi | golang-migrate | Migrasi bernomor dengan up/down |
| Object storage | API S3 lewat AWS SDK for Go v2. Garage untuk lokal ([ADR-003](docs/adr/0003-object-storage.md)) | Binary di luar DB, backend dapat diganti |
| Autentikasi | JWT HS256 + sesi refresh di DB ([ADR-007](docs/adr/0007-actor-lookup-per-request.md)) | Logout dan nonaktif berlaku seketika |
| Password | Argon2id | Standar hashing password saat ini |
| Kontrak API | OpenAPI 3 (`api/openapi.yaml`) + Swagger UI | Satu sumber kontrak HTTP |
| Logging | `log/slog` JSON | Tanpa dependency tambahan |
| Testing | `testing`, testify, `testcontainers-go` | Integration test hermetik di lokal dan CI |
| CI | GitHub Actions | Lint, test, build sejak commit pertama |

pgx dipilih daripada ORM agar query, lock, dan batas transaksi terlihat saat review.

---

## 4. Arsitektur

```mermaid
flowchart TD
    Client[API client] --> Gin[Gin HTTP API]
    Gin --> MW[Middleware: request ID, recovery, auth]
    MW --> Ctrl[Controllers]
    Ctrl --> UC[Usecases]
    UC --> Domain[Domain entities & policies]
    UC --> Ports[Ports: repositories, storage, tx, clock]
    Ports --> PG[PostgreSQL adapter / pgx]
    Ports --> S3A[S3 adapter]
    PG --> DB[(PostgreSQL)]
    S3A --> S3[(Private bucket)]
```

- **Controller:** parse dan validasi format request, petakan hasil dan typed error ke HTTP. Tanpa SQL dan tanpa policy.
- **Usecase:** permission, scope, transisi state, transaksi, kompensasi storage, audit.
- **Repository:** query terparameter, row lock, pagination.
- **Storage adapter:** `Put`, `Get`, `Copy`, `Delete`, `Stat`. Tidak mengenal aturan bisnis.
- **Domain:** entity, status, aturan murni, typed error. Tidak mengimpor Gin, pgx, atau SDK S3.

Dependency mengarah ke dalam. Adapter mengimplementasikan port yang didefinisikan di sisi usecase, dan `bootstrap` merakitnya secara manual. Upload dan approval berjalan sinkron lewat HTTP, tanpa message broker ([ADR-001](docs/adr/0001-modular-monolith.md)).

---

## 5. Modul

| Modul | Usecase utama |
|---|---|
| Identity | Login, refresh, logout, profil |
| Admin | Departemen, user, role, reset password |
| Authorization | Permission dan scope departemen |
| Folder | Buat, daftar, ganti nama, soft delete |
| Document | Upload, detail, edit metadata, soft delete |
| Version | Revisi, riwayat, unduhan streaming |
| Approval | Submit, tugas, approve, reject, cancel |
| Search | List dengan filter di atas proyeksi versi |
| Audit | Tulis event, baca audit per dokumen dan global |
| Platform | Health, config, request ID, error mapping |

Search membaca lewat fungsi proyeksi di database dan tidak pernah memfilter di memori.

---

## 6. Struktur Repository

Struktur target saat implementasi dimulai. Yang sudah ada sekarang: dokumen, `db/`, dan `.env.example`.

```text
doxera/
├── cmd/
│   ├── api/main.go             # server dan subcommand `healthcheck`
│   └── seed/main.go
├── internal/
│   ├── config/
│   ├── domain/
│   ├── controller/http/        # router, controller, dto, response
│   ├── usecase/                # port/, auth/, admin/, document/, approval/, folder/, search/, audit/
│   ├── repository/postgres/
│   ├── storage/s3/
│   ├── middleware/
│   └── bootstrap/
├── api/openapi.yaml            # kontrak HTTP, ditulis sebelum handler
├── db/                         # rancangan skema, proyeksi, dan pemeriksaan desain
├── migrations/                 # 000001 diturunkan dari db/schema.sql dan db/search.sql
├── docs/
├── .github/workflows/ci.yml
├── compose.yaml
├── Dockerfile
├── Makefile
└── go.mod
```

**Aturan penempatan:**

1. Validasi format JSON/form dan status HTTP di `controller`.
2. Aturan bisnis (misalnya review independen) di `usecase`.
3. SQL dan lock di `repository/postgres`.
4. Object key ditentukan usecase, operasi storage di `storage/s3`.
5. DTO HTTP bukan entity domain.
6. `context.Context` diteruskan sampai repository dan storage.

---

## 7. Data Model dan ERD

### 7.1 ERD inti

```mermaid
erDiagram
    DEPARTMENTS ||--o{ USERS : has
    DEPARTMENTS ||--o{ FOLDERS : owns
    DEPARTMENTS ||--o{ DOCUMENTS : owns
    USERS ||--o{ USER_ROLES : assigned
    ROLES ||--o{ USER_ROLES : has
    ROLES ||--o{ ROLE_PERMISSIONS : has
    PERMISSIONS ||--o{ ROLE_PERMISSIONS : grants
    FOLDERS ||--o{ FOLDERS : parent_of
    FOLDERS ||--o{ DOCUMENTS : contains
    USERS ||--o{ DOCUMENTS : owns
    DOCUMENTS ||--o{ DOCUMENT_VERSIONS : has
    DOCUMENTS ||--o{ APPROVAL_REQUESTS : submits
    DOCUMENT_VERSIONS ||--o{ APPROVAL_REQUESTS : targets
    USERS ||--o{ APPROVAL_REQUESTS : approves
    USERS ||--o{ REFRESH_SESSIONS : has
    USERS ||--o{ AUDIT_LOGS : acts
```

### 7.2 Tabel dan invarian

DDL lengkap: [`db/schema.sql`](db/schema.sql).

| Tabel | Invarian |
|---|---|
| `departments` | `code` unik |
| `users` | Email unik tanpa membedakan huruf besar kecil, satu departemen |
| `refresh_sessions` | Satu baris per login dengan ID tetap (`sid`). Menyimpan hash token aktif dan hash sebelumnya untuk deteksi pemakaian ulang |
| `folders` | Parent satu departemen (composite FK), nama sibling aktif unik termasuk di root |
| `documents` | Kode unik dari sequence. `current_version_id` wajib. Pointer versi berupa composite FK `DEFERRABLE INITIALLY DEFERRED`. Versi published wajib `APPROVED` (constraint trigger) |
| `document_versions` | `(document_id, version_no)` dan `object_key` unik. Menyimpan `title`, `description`, `category`, `metadata` (jsonb objek), dan `draft_revision` ([ADR-008](docs/adr/0008-per-version-metadata.md)). Maksimal satu versi terbuka (`DRAFT` atau `PENDING_APPROVAL`) per dokumen |
| `upload_receipts` | Unik per actor, scope, dan key. Commit bersama versi dan audit |
| `approval_requests` | Satu `PENDING` per dokumen, satu hasil approve/reject per versi. Pesan submit dan komentar keputusan terpisah. Keputusan wajib `decided_at` dan `decided_by`, reject dan cancel wajib alasan |
| `audit_logs` | Append-only untuk akun API. Kolom `document_id` dan `department_id` untuk query per dokumen dan per departemen |

**Integritas versi dijaga database** (trigger `document_versions_guard`), bukan hanya usecase:

- Kolom file (`object_key`, `sha256`, `size_bytes`, `mime_type`, nama file, pembuat) tidak pernah berubah.
- Field bisnis hanya berubah saat `DRAFT`.
- Transisi status yang sah: `DRAFT → PENDING_APPROVAL | SUPERSEDED`, `PENDING_APPROVAL → APPROVED | REJECTED | DRAFT`.

**Hak akun runtime `doxera_api`:** `SELECT/INSERT/UPDATE` pada tabel bisnis, `INSERT/SELECT` saja pada `audit_logs` dan `upload_receipts`, `DELETE` hanya pada `user_roles` dan `refresh_sessions`, `USAGE` pada `document_code_seq`, dan tanpa `CREATE` pada skema `public`.

**Kode dokumen:** `nextval('document_code_seq')` diformat `DOX-` + angka minimal enam digit. Kode tetap pada revisi dan retry. Sequence boleh melompati nomor saat rollback.

**Urutan insert dokumen baru (satu transaksi):** `documents` dengan `current_version_id` terisi, `document_versions` (`draft_revision = 1`), `upload_receipts`, lalu `audit_logs`. FK pointer diperiksa saat COMMIT.

### 7.3 Versi current dan published

- `current_version_id`: versi terbaru, apa pun statusnya.
- `published_version_id`: versi approved terakhir, atau `NULL`.
- Upload revisi memindahkan current. Bila current lama masih `DRAFT`, statusnya menjadi `SUPERSEDED` dalam transaksi yang sama.
- Approve memindahkan published. Reject dan cancel tidak mengubah published.
- Setiap versi baru mulai dari `draft_revision = 1` dan menyalin judul, deskripsi, kategori, dan metadata dari current, kecuali yang dikirim dalam request.

| Peristiwa | Current | Published |
|---|---|---|
| Upload awal | v1 `DRAFT` | — |
| Submit v1 | v1 `PENDING_APPROVAL` | — |
| Approve v1 | v1 `APPROVED` | v1 |
| Upload revisi | v2 `DRAFT` | v1 |
| Upload lagi karena file v2 salah | v3 `DRAFT`, v2 `SUPERSEDED` | v1 |
| Submit lalu reject v3 | v3 `REJECTED` | v1 |
| Revisi v4 lalu approve | v4 `APPROVED` | v4 |

---

## 8. Authentication & Authorization

### 8.1 Autentikasi

**Login**

- `POST /auth/login` menerima email dan password.
- Email tidak ada, password salah, dan akun nonaktif menghasilkan `401 INVALID_CREDENTIALS` yang identik. Untuk email yang tidak ada, server tetap memverifikasi terhadap hash tiruan agar waktu respons tidak membocorkan email terdaftar.
- Argon2id dengan parameter tetap: memori 64 MiB, 3 iterasi, 1 thread, salt acak 16 byte.
- Hashing serentak dibatasi semaphore `AUTH_HASH_CONCURRENCY` (default 2). Request yang menunggu lebih dari 2 detik mendapat `503 SERVICE_BUSY`.
- Kebijakan password: 12–128 karakter, tanpa aturan komposisi, tidak sama dengan email. Berlaku untuk pembuatan user dan reset.

**Pembatasan login** (di memori per instance, jendela 15 menit, maksimal 10.000 kunci per limiter, entri tertua dibuang bila penuh):

| Limiter | Kunci | Batas default | Diperiksa |
|---|---|---|---|
| Per IP | IP klien | `LOGIN_IP_MAX_ATTEMPTS` = 50 | Sebelum semaphore hashing |
| Per IP + email | IP dan email lowercase | `LOGIN_MAX_ATTEMPTS` = 5 | Sebelum hashing |
| Per email | Email lowercase | `LOGIN_EMAIL_MAX_ATTEMPTS` = 20 | Sebelum hashing |

- Melewati batas menghasilkan `429 LOGIN_RATE_LIMITED` tanpa memeriksa password. Login sukses menghapus hitungan IP + email.
- IP klien adalah alamat koneksi. Bila koneksi berasal dari CIDR di `TRUSTED_PROXIES`, dipakai entri paling kanan `X-Forwarded-For` yang bukan anggota `TRUSTED_PROXIES`. Gin dikonfigurasi lewat `SetTrustedProxies`, dan defaultnya tidak mempercayai proxy apa pun.
- Login gagal ditulis ke log (email disamarkan sebagai prefiks hash), bukan ke audit, agar penyerang tidak bisa membanjiri tabel append-only. Audit mencatat `AUTH_LOGIN_SUCCESS` dan `AUTH_LOGIN_THROTTLED` (sekali per kunci per jendela).

**Token dan sesi** ([ADR-007](docs/adr/0007-actor-lookup-per-request.md))

- Access JWT berumur `JWT_ACCESS_TTL` (default 15 menit) dengan claim `sub`, `sid`, `iat`, `exp`. Ditandatangani HS256. Verifier menolak algoritma lain termasuk `none`. Secret minimal 32 byte, diperiksa saat startup.
- Setiap request terlindungi memvalidasi JWT, lalu memuat user aktif, departemen, permission, dan sesi `sid` dari PostgreSQL dalam satu query. User nonaktif, sesi tidak ada, dicabut, atau kedaluwarsa menghasilkan `401 UNAUTHORIZED`. Gagal query menghasilkan `503 SERVICE_UNAVAILABLE` tanpa fallback ke claim.
- Login membuat satu baris sesi dengan masa berlaku absolut `JWT_REFRESH_TTL` sejak login. Refresh token adalah 32 byte acak, hanya hash SHA-256-nya yang disimpan.
- **Refresh:** cari sesi dari hash, lalu lock user → sesi. Cek ulang status user, `revoked_at`, dan `expires_at` (waktu PostgreSQL). Simpan hash lama ke `prev_token_hash`, ganti `token_hash`, isi `rotated_at`, dan terbitkan access JWT dengan `sid` yang sama. Expiry sesi tidak diperpanjang.
- **Deteksi pemakaian ulang:** token yang cocok dengan `prev_token_hash`:
  - dalam 30 detik setelah rotasi: `401` tanpa mencabut sesi, untuk menampung retry client yang sah;
  - setelah itu: cabut sesi dan catat `AUTH_REFRESH_REUSED`, karena token kemungkinan dicuri.
- **Logout:** `POST /auth/logout` memakai access JWT bearer tanpa body. Route ini hanya memvalidasi tanda tangan dan `exp`, tanpa pemeriksaan sesi, agar logout berulang tetap `204`. Server lock user → sesi `sid` milik `sub`, lalu mengisi `revoked_at` bila belum. Setelah commit, access token dan refresh token sesi itu ditolak. Sesi lain tidak terpengaruh.
- Refresh dan logout yang bersamaan diserialkan lock yang sama. Siapa pun yang menang, setelah logout commit tidak ada token sesi itu yang berlaku.
- **Nonaktif dan reset password:** lock user, ubah status atau hash, cabut semua sesi aktif, dan catat audit dalam satu transaksi. Reaktivasi tidak menghidupkan sesi lama, jadi user harus login ulang.
- Unduhan yang sudah mulai streaming tidak diputus oleh logout atau nonaktif.

**Bootstrap akun** lewat `cmd/seed`, bukan endpoint publik:

- Password dari `SEED_ADMIN_PASSWORD` dan `SEED_DEMO_PASSWORD`. Seed keluar nonnol bila nilai kosong atau melanggar kebijakan password.
- Semua environment: departemen `ADMIN`, role dan permission, serta akun admin.
- Hanya `APP_ENV=development`: departemen Legal dan Finance beserta akun demo (§20).

### 8.2 Roles

Otorisasi selalu berdasarkan permission, tidak pernah nama role.

| Permission | Arti |
|---|---|
| `documents.read` | Melihat dokumen, folder, dan proyeksi versi yang terlihat |
| `documents.download` | Mengunduh file versi yang terlihat |
| `documents.create`, `versions.create`, `documents.update`, `documents.delete` | Membuat, merevisi, mengedit, dan menghapus dokumen yang boleh diedit actor |
| `versions.read_unpublished` | Melihat versi selain published, bila ada relasi akses (§8.3) |
| `documents.manage_department` | Bertindak sebagai pengelola semua dokumen di departemen sendiri |
| `approvals.submit`, `approvals.review`, `approvals.cancel` | Mengajukan, meninjau bila ditugaskan, membatalkan |
| `folders.manage` | Membuat, mengganti nama, menghapus folder |
| `users.read`, `users.manage` | Membaca dan mengelola user |
| `departments.manage` | Membuat dan mengubah departemen |
| `audit.read_department`, `audit.read` | Membaca audit departemen sendiri atau semua departemen |
| `scope.all_departments` | Scope lintas departemen |

Seed role → permission:

| Permission | ADMIN | MANAGER | CONTRIBUTOR | APPROVER | VIEWER |
|---|---|---|---|---|---|
| `documents.read`, `documents.download` | ✓ | ✓ | ✓ | ✓ | ✓ |
| `documents.create`, `versions.create`, `documents.update` | ✓ | ✓ | ✓ | | |
| `documents.delete`, `folders.manage`, `documents.manage_department`, `audit.read_department`, `users.read` | ✓ | ✓ | | | |
| `versions.read_unpublished` | ✓ | ✓ | ✓ | ✓ | |
| `approvals.submit`, `approvals.cancel` | ✓ | ✓ | ✓ | | |
| `approvals.review` | ✓ | ✓ | | ✓ | |
| `users.manage`, `departments.manage`, `audit.read`, `scope.all_departments` | ✓ | | | | |

ADMIN = `SYSTEM_ADMIN`, MANAGER = `DEPT_MANAGER`.

### 8.3 Authorization berlapis

Setiap request per resource melewati dua pemeriksaan: permission tindakan, lalu scope resource. Urutan hasilnya:

1. Resource tidak ada atau tidak terlihat: `404` (identik untuk keduanya).
2. Terlihat tetapi tindakan dilarang: `403`.
3. Diizinkan tetapi state tidak cocok: `409`.

**Siapa yang boleh mengedit dokumen** (PATCH, revisi, submit, soft delete): actor dengan permission tindakan itu, dan salah satu dari: owner dokumen, punya `documents.manage_department` di departemen dokumen, atau punya `scope.all_departments`. Bila owner dinonaktifkan atau pindah departemen, manager departemen tetap bisa melanjutkan.

**Siapa yang melihat versi non-published:** actor dengan `versions.read_unpublished`, dan salah satu dari: owner, approver yang ditugaskan pada versi itu (request selain `CANCELLED`), `documents.manage_department` di departemennya, atau `scope.all_departments`. Assignment pada versi lain tidak cukup. Predikat yang sama dipakai di proyeksi pencarian (§12).

**Visibilitas approval:** request hanya terlihat oleh pengaju, approver yang ditugaskan, pemilik `documents.manage_department` di departemen dokumen, dan `scope.all_departments`. Pihak lain mendapat `404 NOT_FOUND`. Pihak yang terlihat tetapi bukan approver yang ditugaskan mendapat `403 APPROVAL_NOT_ASSIGNED` saat approve atau reject.

**Review independen:** approver harus aktif, ditugaskan, punya `approvals.review` di departemen dokumen, dan bukan pengaju, owner, maupun pembuat versi, termasuk bila ia admin.

**Aturan pengelolaan user:**

- Admin tidak bisa menonaktifkan dirinya sendiri atau mencabut role `SYSTEM_ADMIN` dari admin aktif terakhir (`409 LAST_ADMIN`).
- Pindah departemen ditolak bila user masih memiliki dokumen aktif atau ditugaskan pada approval `PENDING` (`409 USER_HAS_ACTIVE_WORK`). Pengajuan yang tertahan diselesaikan lewat cancel.
- Menonaktifkan approver tidak mengubah request `PENDING`. Pengaju atau manager membatalkannya lalu mengajukan ke approver lain.

---

## 9. Document Storage & File Lifecycle

### 9.1 Model penyimpanan

- PostgreSQL menyimpan metadata, status, SHA-256, dan object key. Bucket bersifat privat.
- Object key: `documents/{document_id}/versions/{version_id}/original`. Nama file asli hanya untuk tampilan dan header unduhan.

### 9.2 Upload

```mermaid
sequenceDiagram
    participant C as Client
    participant U as Usecase
    participant S as S3
    participant D as PostgreSQL
    C->>U: POST /documents (multipart, Idempotency-Key)
    U->>D: Cek receipt yang sudah commit
    U->>U: Batasi ukuran, staging, cek signature, hitung SHA-256
    U->>S: PutObject (key unik)
    U->>D: BEGIN; document + version + receipt + audit; COMMIT
    alt Commit sukses
        U-->>C: 201
    else Rollback terkonfirmasi
        U->>S: DeleteObject (best effort, dicatat bila gagal)
        U-->>C: error bertipe
    else Hasil commit tidak pasti
        U->>D: Cek receipt di primary
        U-->>C: 201 bila terbukti, selain itu 503 UPLOAD_COMMIT_UNKNOWN
    end
```

**Batas upload:**

- `MAX_UPLOAD_BYTES` (default 25 MiB) untuk file, `MAX_UPLOAD_REQUEST_BYTES` (default 26 MiB) untuk seluruh body multipart. Batas request harus lebih besar.
- Slot staging per instance `MAX_CONCURRENT_UPLOADS` (default 4) diambil sebelum membaca body. Slot penuh menghasilkan `429 UPLOAD_CAPACITY_EXCEEDED` tanpa staging, object, atau row.
- Body dibatasi di reader, termasuk request chunked. Melewati batas menghasilkan `413 FILE_TOO_LARGE` tanpa PutObject.
- File staging dihapus pada sukses, error, dan pembatalan client.

### 9.3 Konsistensi PostgreSQL dan storage

PostgreSQL dan S3 tidak punya transaksi bersama.

1. Validasi akses dan isi.
2. Upload object dengan key baru.
3. Simpan dokumen, versi, pointer, receipt, dan audit dalam satu transaksi.
4. `TxManager` membedakan `Committed`, `RolledBack`, dan `CommitUnknown`. Hanya `RolledBack` boleh menghapus object baru.
5. Pada `CommitUnknown`, cek receipt di primary dengan context baru berbatas waktu. Bila terbukti commit, kembalikan hasil tersimpan. Bila tidak dapat dipastikan, simpan object dan kembalikan `503 UPLOAD_COMMIT_UNKNOWN`.
6. Object tanpa referensi dilaporkan oleh reconciliation read-only (M03) dan dihapus lewat prosedur operasi, bukan otomatis.

### 9.4 Idempotensi upload

- `POST /documents` dan `POST /documents/:id/versions` wajib `Idempotency-Key`: 1–128 karakter ASCII tercetak tanpa spasi, case-sensitive.
- Scope: actor + `create`, atau actor + `document:<uuid>` untuk revisi.
- Hash request = SHA-256 dari byte file (atau `copy_from_version_no`) dan field yang **dikirim client** dalam JSON kanonik (kunci terurut). Nilai yang disalin server dari current tidak ikut di-hash, agar edit draft di antara request pertama dan retry tidak membuat retry sah dianggap konflik.
- Receipt diperiksa sebelum PutObject dan sebelum syarat mutasi. Hash cocok: kembalikan `201` dengan data asli setelah memeriksa akses terkini. Hash berbeda: `409 UPLOAD_IDEMPOTENCY_CONFLICT`.
- Pada revisi, receipt diperiksa lagi setelah lock dokumen. Tabrakan receipt dari dua request serentak diselesaikan constraint unik: yang kalah rollback, membersihkan object miliknya, lalu membaca receipt pemenang.
- Receipt tidak dipurge pada v1.0.

### 9.5 Revisi

- Hanya untuk dokumen aktif. Ditolak `409 DOCUMENT_PENDING_APPROVAL` bila current sedang ditinjau.
- Lock `documents FOR UPDATE`, tentukan `version_no` berikutnya, set current lama ke `SUPERSEDED` bila masih `DRAFT`, insert versi baru, pindahkan pointer. Indeks unik versi terbuka dan `(document_id, version_no)` menjadi pengaman akhir.
- **Sumber file**, salah satu:
  - `file` multipart baru;
  - `copy_from_version_no` (M02): server menyalin object versi itu ke key baru (`CopyObject`) dan menyalin `sha256`. Dipakai untuk memperbaiki metadata versi yang sudah diputuskan tanpa mengunggah ulang. Versi sumber harus terlihat oleh actor.

### 9.6 Unduhan

- `GET /documents/:id/download` mengunduh versi published. Dokumen terlihat tetapi belum punya versi published: `409 DOCUMENT_NOT_PUBLISHED`. Tanpa `documents.download`: `403`.
- `GET /documents/:id/versions/:versionNo/download` mengecek izin per versi. Versi tidak ada atau tidak terlihat: `404 DOCUMENT_NOT_FOUND`.
- File selalu di-stream lewat API, tanpa URL storage publik.
- Header: `Content-Disposition: attachment` dengan nama file disanitasi, MIME dari allowlist, `X-Content-Type-Options: nosniff`.
- **Urutan:**
  1. Buka object dan baca `min(4096, size_bytes)` byte pertama. Gagal: `503 STORAGE_UNAVAILABLE`, tanpa audit.
  2. Commit audit `DOCUMENT_DOWNLOAD_STARTED` dalam transaksi pendek (`AUDIT_TIMEOUT`). Gagal atau tidak terkonfirmasi: `503 AUDIT_UNAVAILABLE`, tanpa header unduhan atau byte file.
  3. Tulis header, buffer awal, lalu sisa stream. Putus di tengah dicatat di log.

### 9.7 Keamanan file

- Kredensial storage hanya di server, dengan key yang dibatasi ke satu bucket.
- Tipe file diperiksa dari ekstensi dan isi. DOCX dibatasi 100 MiB setelah dekompresi dan 1.000 entri ZIP.
- File tidak pernah dieksekusi atau dirender di server.
- Belum ada pemindaian antivirus (batasan v1.0).

---

## 10. Approval Workflow (Single-Step)

### 10.1 State machine

```mermaid
stateDiagram-v2
    [*] --> DRAFT: upload
    DRAFT --> PENDING_APPROVAL: submit
    DRAFT --> SUPERSEDED: revisi baru diunggah
    PENDING_APPROVAL --> APPROVED: approve
    PENDING_APPROVAL --> REJECTED: reject
    PENDING_APPROVAL --> DRAFT: cancel
    APPROVED --> [*]
    REJECTED --> [*]
    SUPERSEDED --> [*]
```

Status versi ada di `document_versions`, status pengajuan di `approval_requests`. Transisi selain di atas ditolak trigger database.

### 10.2 Submit

Body: `version_id`, `draft_revision`, `approver_id`, `message` opsional.

1. Actor boleh mengedit dokumen (§8.3) dan punya `approvals.submit`.
2. Setelah lock dokumen, `version_id` dan `draft_revision` harus sama dengan current `DRAFT`. Bila tidak: `409 VERSION_CONFLICT`.
3. Tidak ada request `PENDING` untuk dokumen ini.
4. Approver memenuhi aturan review independen (§8.3). Bila tidak: `409 APPROVER_NOT_ELIGIBLE`.
5. Dalam satu transaksi: buat request `PENDING` dengan `submit_message`, ubah versi ke `PENDING_APPROVAL`, catat `APPROVAL_SUBMITTED` (memuat `version_id`, `draft_revision`, `sha256`).
6. Sejak itu baris versi membeku dan menjadi isi yang ditinjau.

### 10.3 Approve dan reject

- Syarat setelah lock: dokumen aktif, request `PENDING`, versi masih current dan `PENDING_APPROVAL`, actor adalah approver yang ditugaskan dan masih memenuhi aturan review independen.
- Approve: request dan versi `APPROVED`, `published_version_id` menunjuk versi itu, `decided_by` dan `decided_at` terisi, audit `APPROVAL_APPROVED`.
- Reject: body `reason` wajib (1–1000 karakter setelah trim) disimpan di `decision_comment`. Request dan versi `REJECTED`, published tidak berubah, audit `APPROVAL_REJECTED`.

### 10.4 Cancel

- Body `reason` wajib. Actor punya `approvals.cancel` dan merupakan pengaju, atau punya `documents.manage_department` di departemen dokumen, atau `scope.all_departments`. Status sebagai approver saja tidak cukup.
- Dalam satu transaksi: request `CANCELLED` dengan `decision_comment`, versi kembali `DRAFT` dengan `draft_revision + 1`, audit `APPROVAL_CANCELLED`. Respons `200`.
- Assignment yang dibatalkan berhenti memberi akses ke draft.

### 10.5 Concurrency

- **Urutan lock global:** folder → document → approval request → version → user. Folder dan user dikunci `FOR SHARE` kecuali saat diubah.
- Status actor dan approver diperiksa ulang di bawah lock (`FOR SHARE` pada baris user), sehingga user yang dinonaktifkan di tengah transaksi tidak bisa memutuskan.
- Keputusan kedua pada request yang sama: `409 APPROVAL_ALREADY_DECIDED`. Indeks unik mencegah dua `PENDING` per dokumen dan dua hasil terminal per versi.
- Soft delete dokumen memakai lock dokumen yang sama. Selama ada `PENDING`: `409 DOCUMENT_PENDING_APPROVAL`.

---

## 11. Folder & Metadata Management

### 11.1 Folder

- Satu departemen per folder, parent dan child satu departemen, nama sibling aktif unik (`409 FOLDER_NAME_CONFLICT`).
- Kedalaman maksimal 5. Subfolder di level 5 menghasilkan `400 VALIDATION_ERROR`.
- Tidak ada pemindahan folder pada v1.0, jadi siklus tidak bisa terbentuk.
- Membuat subfolder atau upload ke folder mengunci folder tujuan `FOR SHARE`. Soft delete mengunci `FOR UPDATE`, lalu memeriksa isi. Folder berisi subfolder atau dokumen aktif: `409 FOLDER_NOT_EMPTY`.
- Membaca folder cukup dengan `documents.read`.

### 11.2 Metadata

- `title`, `description`, `category` adalah kolom versi. Key-value bebas disimpan sebagai objek `jsonb` pada `metadata`.
- Batas: maksimal 20 key, key 80 karakter, value string 500 karakter. Key dinormalisasi dan karakter kontrol dibuang.
- `PATCH /documents/:id` mengubah current `DRAFT` dan wajib membawa `version_id` serta `draft_revision`:
  - current `PENDING_APPROVAL`: `409 DOCUMENT_PENDING_APPROVAL`;
  - current `APPROVED` atau `REJECTED`: `409 INVALID_APPROVAL_STATE` (buat revisi dengan `copy_from_version_no`);
  - pasangan tidak cocok: `409 VERSION_CONFLICT`, tanpa mutasi atau audit sukses, termasuk untuk patch yang hasilnya tidak mengubah apa pun.
- PATCH yang mengubah nilai menaikkan `draft_revision` di transaksi yang sama dengan audit. Bila `metadata` dikirim, seluruh objek diganti.

---

## 12. Search Design (Tanpa Elasticsearch)

- Proyeksi per actor didefinisikan sekali sebagai fungsi SQL `visible_documents(...)` di [`db/search.sql`](db/search.sql). Fungsi itu memilih current bila terlihat oleh actor, selain itu published, dan mengecualikan dokumen yang tidak punya keduanya.
- Fungsi ditandai `STABLE` sehingga planner menyisipkan isinya ke query luar dan indeks tetap terpakai (diverifikasi di `design-checks.sql`, kasus C10).
- Repository menyusun filter di luar fungsi. Setiap filter hanya ditambahkan bila parameternya dikirim:

| Parameter | Predikat |
|---|---|
| `q` | `title` atau `code` `ILIKE` dengan `%`, `_`, `\` di-escape |
| `folder_id`, `category`, `owner_id`, `latest_status` | Kesetaraan pada kolom proyeksi |
| `has_published` | `published_version_id IS [NOT] NULL` |
| `metadata_key` + `metadata_value` | `metadata @> jsonb_build_object(key, value)` (exact match, indeks GIN) |
| `department_id` | Hanya untuk `scope.all_departments`, selain itu `400` |
| `sort` | Allowlist `created_at_desc` (default) atau `title_asc`, selalu ditutup `id` agar urutan stabil |

- List dan total memakai fungsi dan filter yang sama, sehingga total tidak pernah menghitung versi yang tidak terlihat.
- Riwayat dan unduhan versi tertentu tidak memakai proyeksi. Keduanya mengecek izin per versi (§8.3).
- Indeks trigram untuk `q` ditambahkan di M03 bila `EXPLAIN (ANALYZE, BUFFERS)` pada dataset uji (§2.2) menunjukkan kebutuhan. Pencarian substring pada nilai metadata tidak didukung.

---

## 13. REST API Design

- Base URL bisnis: `/api/v1`. Route operasional (`/health/*`, `/swagger/*`) ada di root server, dan `/metrics` di listener terpisah.
- Autentikasi: `Authorization: Bearer <access_token>`. JSON kecuali upload (`multipart/form-data`).
- Kontrak lengkap, DTO, dan aturan pagination ada di [referensi API](docs/reference/api.md), lalu di `api/openapi.yaml` setelah dibuat. Pembagian endpoint per milestone ada di [roadmap](ROADMAP.md).

### 13.1 Identitas dan admin

| Method | Endpoint | Permission |
|---|---|---|
| POST | `/auth/login`, `/auth/refresh` | Publik |
| POST | `/auth/logout` | JWT valid |
| GET | `/me` | Terautentikasi |
| GET | `/departments` | Terautentikasi |
| POST, PATCH | `/departments`, `/departments/:id` | `departments.manage` |
| GET | `/users` | `users.read` |
| GET | `/users?eligible_approvers=true` | `approvals.submit` |
| POST, PATCH | `/users`, `/users/:id` | `users.manage` |
| POST | `/users/:id/password-reset` | `users.manage` |

Mode `eligible_approvers` hanya mengembalikan `id` dan `full_name` user aktif di departemen actor yang punya `approvals.review`, tanpa actor sendiri.

### 13.2 Folder

| Method | Endpoint | Permission |
|---|---|---|
| GET | `/folders`, `/folders/:id` | `documents.read` |
| POST, PATCH, DELETE | `/folders`, `/folders/:id` | `folders.manage` |

### 13.3 Dokumen dan versi

| Method | Endpoint | Permission |
|---|---|---|
| POST | `/documents` | `documents.create` |
| GET | `/documents`, `/documents/:id` | `documents.read` |
| PATCH | `/documents/:id` | `documents.update` + boleh mengedit |
| DELETE | `/documents/:id` | `documents.delete` + boleh mengedit |
| POST | `/documents/:id/versions` | `versions.create` + boleh mengedit |
| GET | `/documents/:id/versions` | `documents.read`, izin per versi |
| GET | `/documents/:id/download`, `/documents/:id/versions/:versionNo/download` | `documents.download` |

### 13.4 Approval

| Method | Endpoint | Permission |
|---|---|---|
| POST | `/documents/:id/submit` | `approvals.submit` + boleh mengedit |
| GET | `/approvals/tasks` | `approvals.review` |
| GET | `/documents/:id/approvals` | `documents.read`, hanya request yang terlihat |
| POST | `/approvals/:id/approve`, `/approvals/:id/reject` | `approvals.review` + ditugaskan |
| POST | `/approvals/:id/cancel` | `approvals.cancel` |

### 13.5 Audit dan operasional

| Method | Endpoint | Permission |
|---|---|---|
| GET | `/documents/:id/audits` | `audit.read_department` (departemen sendiri) atau `audit.read` |
| GET | `/audit-logs` | `audit.read` |
| GET | `/health/live`, `/health/ready` | Publik |
| GET | `/swagger/*any` | Hanya bila `SWAGGER_ENABLED=true` |

### 13.6 Envelope dan status

- Sukses: `{"data": ..., "request_id": "..."}`. List menambah `meta` (`page`, `limit`, `total`, `total_pages`).
- Error: `{"error": {"code", "message", "details"}, "request_id"}`.
- Status: `200` baca/ubah, `201` dibuat, `204` tanpa body (logout, soft delete, reset password), `400`, `401`, `403`, `404`, `409`, `413`, `415`, `429`, `500`, `503`. Doxera tidak memakai `422`.
- Daftar kode error stabil ada di [referensi error](docs/reference/errors.md).

---

## 14. Kontrak Port dan Dependency Injection

| Port | Tanggung jawab | Catatan |
|---|---|---|
| Repository per agregat (`Department`, `User`, `Session`, `Folder`, `Document`, `Version`, `Approval`, `Audit`) | Query terparameter, lock, pagination | Metode yang mengunci hanya dipanggil dengan executor transaksi |
| `ObjectStorage` | `Put`, `Get`, `Copy`, `Delete`, `Stat` | Tanpa aturan bisnis |
| `TxManager` | `WithinTx(ctx, fn)` → `Committed`, `RolledBack`, atau `CommitUnknown` | Hanya `RolledBack` memicu kompensasi storage. Error `COMMIT` tidak otomatis dianggap rollback |
| `Clock` | Waktu aplikasi untuk tes deterministik | Kedaluwarsa sesi memakai waktu PostgreSQL |
| `PasswordHasher`, `TokenIssuer` | Argon2id dan JWT HS256 | Hashing melalui semaphore |

Transaksi diteruskan lewat executor eksplisit, bukan variabel global atau `context.Context` sebagai penyimpan data.

**Urutan bootstrap:** load config (gagal cepat), logger, pgxpool + cek versi skema, klien S3, repository, usecase, controller, router + middleware, HTTP server + graceful shutdown.

---

## 15. Error Handling, Audit, dan Observability

### 15.1 Error

- Usecase mengembalikan typed error. Satu error mapper menerjemahkannya ke status dan kode stabil.
- Error SQL dan storage tidak pernah dikirim ke client.
- Unique violation (`23505`) dipetakan ke `409` sesuai constraint, misalnya `EMAIL_ALREADY_EXISTS` atau `FOLDER_NAME_CONFLICT`.
- Setiap panggilan DB dan storage memakai timeout (`DB_QUERY_TIMEOUT`, `STORAGE_OP_TIMEOUT`).

### 15.2 Audit

| Event | Pemicu |
|---|---|
| `AUTH_LOGIN_SUCCESS`, `AUTH_LOGIN_THROTTLED`, `AUTH_REFRESH_REUSED` | Autentikasi |
| `DOCUMENT_CREATED`, `DOCUMENT_METADATA_UPDATED`, `DOCUMENT_VERSION_CREATED`, `DOCUMENT_DELETED` | Mutasi dokumen |
| `DOCUMENT_DOWNLOAD_STARTED` | Unduhan diotorisasi dan pembacaan awal berhasil |
| `APPROVAL_SUBMITTED`, `APPROVAL_APPROVED`, `APPROVAL_REJECTED`, `APPROVAL_CANCELLED` | Approval |
| `FOLDER_CREATED`, `FOLDER_UPDATED`, `FOLDER_DELETED` | Folder |
| `DEPARTMENT_CREATED`, `DEPARTMENT_UPDATED` | Departemen |
| `USER_CREATED`, `USER_ROLE_CHANGED`, `USER_STATUS_CHANGED`, `USER_DEPARTMENT_CHANGED`, `USER_PASSWORD_RESET` | User |

- Insert audit berada dalam transaksi yang sama dengan mutasi. Bila insert audit gagal, mutasi ikut rollback.
- Kolom: actor, aksi, resource, `document_id` dan `department_id` bila relevan, request ID, IP, user agent, detail tersanitasi.
- Tidak pernah menyimpan token, password, isi file, atau email mentah dari login gagal.
- Append-only bagi akun API. Audit bersifat application-level, bukan bukti kriptografis.

### 15.3 Logging

- Log JSON per request: `request_id`, method, **route template** (bukan path atau query string), status, durasi, actor ID.
- Event bisnis memakai `module` dan `event`.
- Tidak mencatat body, token, password, isi file, query string pencarian, atau nama file.

### 15.4 Health, readiness, shutdown

- `/health/live`: `200` selama proses merespons.
- `/health/ready`: `200` bila PostgreSQL merespons dan versi skema sama dengan versi yang di-embed di binary. Hasil di-cache 5 detik. Status storage dari probe latar belakang (setiap 15 detik) ditampilkan di body `checks.storage` tanpa memengaruhi status, agar gangguan storage tidak mematikan login dan approval.
- **Graceful shutdown** saat SIGTERM:
  1. readiness langsung `503`;
  2. tunggu `SHUTDOWN_DRAIN_DELAY` (default 5 detik) agar load balancer berhenti mengirim;
  3. `Shutdown()` menunggu request berjalan sampai `HTTP_SHUTDOWN_TIMEOUT` (default 30 detik);
  4. unduhan yang melewati batas diputus dan dicatat, lalu pool DB ditutup.
- `stop_grace_period` container harus lebih panjang dari langkah 2 + 3 (default Compose: 40 detik).

### 15.5 Metrik (M03)

Endpoint Prometheus di `METRICS_ADDR` (default `127.0.0.1:9090`), terpisah dari listener publik:

- request, latensi, dan error per route template;
- upload sukses/gagal dan byte;
- jumlah approval per status;
- kegagalan storage dan cleanup;
- utilisasi pool DB;
- login yang dibatasi.

---

## 16. Security Threats dan Mitigations

| Risiko | Mitigasi |
|---|---|
| IDOR/BOLA | Scope di query dan pemeriksaan per resource pada setiap detail, unduhan, dan mutasi |
| Kebocoran lintas departemen | Scope dari actor terautentikasi, tidak pernah dari `department_id` request |
| File tertimpa | Key unik per versi, trigger menolak perubahan kolom file |
| Upload berbahaya | Batas ukuran, signature, batas dekompresi DOCX, bucket privat. Antivirus belum ada |
| Self-approval | Review independen dicek saat submit dan saat keputusan |
| Race approval | Transaksi, urutan lock tetap, indeks unik parsial |
| Brute force dan enumerasi login | Tiga limiter, respons `401` identik dengan hash tiruan |
| Kehabisan memori karena hashing | Semaphore dengan `503 SERVICE_BUSY` |
| Pencurian refresh token | Hash di DB, rotasi, pencabutan sesi saat token lama dipakai ulang |
| JWT algorithm confusion | Hanya HS256, secret minimal 32 byte |
| Spoofing IP | `X-Forwarded-For` hanya dari `TRUSTED_PROXIES` |
| Banjir audit | Login gagal hanya di log |
| SQL injection | Query terparameter, allowlist kolom sort, escape wildcard `LIKE` |
| Path traversal | Key acak, nama file disanitasi |
| Kebocoran lewat error | Satu error mapper, tanpa detail internal |
| Penyalahgunaan cross-origin | `CORS_ALLOWED_ORIGINS`, default menolak semua origin |
| Slowloris dan klien lambat | `HTTP_READ_HEADER_TIMEOUT` pendek, deadline per route upload dan unduhan |
| Hak DB berlebih | Akun runtime non-owner, tanpa `CREATE` pada `public`, tanpa `DELETE` pada data bisnis |

Rincian operasional ada di [deployment](docs/operations/deployment.md#keamanan-operasional).

---

## 17. Deployment & Configuration

### 17.1 Docker Compose lokal

```mermaid
flowchart LR
    Dev[Developer] --> API[api :8080]
    API --> PG[(postgres :5432)]
    API --> GA[(garage :3900)]
    MIG[migrate] --> PG
    INIT[init-storage] --> GA
    SEED[seed, profile tools] --> PG
```

1. `postgres` (PostgreSQL 18) dan `garage` punya healthcheck.
2. `migrate` memakai akun bootstrap: membuat role `doxera_api` secara idempoten dengan `POSTGRES_APP_PASSWORD`, lalu `migrate up`. Keluar nonnol bila gagal.
3. `init-storage` memakai token admin Garage: menetapkan layout node tunggal, membuat bucket, mengimpor key API dari `.env`, dan memberi key itu izin baca/tulis hanya pada bucket tersebut. Aman dijalankan ulang.
4. `api` menunggu keduanya dengan `service_completed_successfully` dan hanya menerima `DATABASE_URL` serta key S3 runtime.
5. `seed` (profile `tools`) menunggu `migrate`: `docker compose run --rm seed`.
6. Port dipublikasikan ke `127.0.0.1` saja. Container API: user non-root, filesystem root read-only, `tmpfs` staging minimal `MAX_CONCURRENT_UPLOADS × MAX_UPLOAD_BYTES` + 25%, `mem_limit`, `stop_grace_period: 40s`, `no-new-privileges`, healthcheck `doxera healthcheck`.
7. Panduan memakai `docker compose up -d --wait`.

### 17.2 Environment variables

Daftar lengkap dengan default dan validasi ada di [referensi konfigurasi](docs/reference/configuration.md). Template lokal: [`.env.example`](.env.example).

- `APP_ENV` wajib diisi (`development`, `staging`, atau `production`) tanpa default.
- Di luar `development`, loader menolak nilai berawalan `replace-with-`, mewajibkan `sslmode=require` atau lebih ketat di `DATABASE_URL`, mewajibkan `S3_USE_SSL=true`, dan menolak `SWAGGER_ENABLED=true`.
- API membaca `DATABASE_URL`. Compose menyusunnya dari `POSTGRES_APP_PASSWORD`, jadi password harus aman untuk URL (misalnya dari `openssl rand -hex 24`).

### 17.3 Perintah Makefile

Membutuhkan GNU make. Di Windows, gunakan Git Bash atau WSL.

```text
make dev               # docker compose up -d --build --wait
make down              # docker compose down
make seed              # docker compose run --rm seed
make db-check          # bash db/check.sh (pemeriksaan desain skema)
make test              # go test -race ./...
make test-integration  # integration test dengan testcontainers-go
make lint              # golangci-lint run (versi dipin)
make openapi-check     # validasi api/openapi.yaml dan cocokkan dengan route Gin
make build             # binary
make check             # lint + test + build + openapi-check
make demo              # skenario §20 otomatis (M04)
make backup            # pg_dump lalu salin bucket (M04)
make restore-test      # pulihkan ke project Compose terpisah lalu verifikasi (M04)
```

`migrate down` hanya untuk development.

### 17.4 CI

Berjalan pada PR dan push ke `master`. Versi Go diambil dari `go.mod` (`go-version-file`).

| Sejak | Langkah |
|---|---|
| M01a | `gofmt`, `go vet`, `golangci-lint` (termasuk gosec), `go test -race`, integration test, `govulncheck`, build, `make db-check` |
| M01b | `make openapi-check` |
| M03 | Tes kontrak respons terhadap `api/openapi.yaml` (`kin-openapi`) |
| M04 | Build image, scan image, SBOM dan provenance, tanda tangan `cosign`, rilis ke GHCR, Dependabot untuk `gomod`, `docker`, `github-actions`, action dipin dengan SHA |

---

## 18. Testing Strategy

Kasus uji beserta ID-nya ada di [rencana uji](docs/testing/test-plan.md). Prioritas:

1. Transisi approval, review independen, dan scope departemen.
2. Pointer current/published dan invarian versi.
3. Kompensasi upload dan hasil commit tidak pasti.
4. Proyeksi pencarian, filter, dan total.
5. Sesi: rotasi, pemakaian ulang, logout, nonaktif.
6. Jalur HTTP utama dan input invalid.

**Jenis tes:**

- Unit test usecase dengan fake port.
- Integration test repository, migrasi up/down, dan adapter S3 dengan `testcontainers-go`.
- Concurrency test dengan barrier: keputusan ganda, cancel vs keputusan, revisi serentak, refresh vs logout, delete folder vs insert isi.
- `db/design-checks.sql` untuk invarian skema, berjalan di CI.
- HTTP test dengan `httptest`.

Persentase coverage global bukan satu-satunya gerbang kualitas.

---

## 19. Operasional dan Batasan

### 19.1 Backup dan restore

- Backup PostgreSQL lebih dulu (`pg_dump` atau snapshot), lalu salin bucket (misalnya `rclone`).
- Urutan ini aman karena object selalu ditulis sebelum metadata di-commit. Object yang lebih baru dari dump hanya menjadi orphan, bukan referensi yang hilang.
- Uji restore secara berkala: referensi tanpa object harus nol, dan checksum sampel harus cocok.

### 19.2 Batasan v1.0

- Satu organisasi, tanpa berbagi lintas departemen, approval satu tahap.
- Tanpa antivirus, OCR, tanda tangan digital, dan notifikasi.
- Unduhan lewat API, belum ada presigned URL.
- Object orphan dapat muncul bila proses mati di antara upload dan commit, dan dilaporkan reconciliation.
- Audit bersifat application-level. Tabel audit dan receipt hanya bertambah, retention di M07.
- Limiter login dan slot upload dihitung per instance.
- Pencarian metadata hanya exact match.
- User tidak bisa mengganti password sendiri. Admin menetapkan password, dan user sebaiknya diberi password baru langsung.
- Garage tidak mendukung object lock. Immutability dijamin aplikasi dan trigger DB, sedangkan key API masih bisa menghapus object (dibutuhkan untuk kompensasi).

---

## 20. Skenario Demo End-to-End

Akun seed (hanya `development`, password dari `SEED_DEMO_PASSWORD`):

| Akun | Role | Departemen |
|---|---|---|
| `admin@doxera.local` | `SYSTEM_ADMIN` | ADMIN |
| `staff.legal@doxera.local` | `CONTRIBUTOR` | Legal |
| `manager.legal@doxera.local` | `DEPT_MANAGER` | Legal |
| `approver.legal@doxera.local` | `APPROVER` | Legal |
| `viewer.legal@doxera.local` | `VIEWER` | Legal |
| `staff.finance@doxera.local` | `CONTRIBUTOR` | Finance |
| `manager.finance@doxera.local` | `DEPT_MANAGER` | Finance |
| `approver.finance@doxera.local` | `APPROVER` | Finance |

Setiap departemen punya dua reviewer (manager dan approver), sehingga dokumen milik salah satunya tetap bisa ditinjau.

| Langkah | Tersedia sejak |
|---|---|
| 1. Staf Legal login dan upload `docs/examples/contract-v1.pdf`, v1 `DRAFT` | M01a |
| 2. Staf Finance mencoba membaca dokumen Legal: `404` | M01a |
| 3. Viewer Legal tidak melihat dokumen yang belum published | M01a |
| 4. Staf Legal mengajukan v1 ke approver Legal | M01b |
| 5. Approver menyetujui, v1 published, viewer bisa mengunduh | M01b |
| 6. Staf Legal upload v2 dan mengajukannya, approver menolak dengan alasan, published tetap v1 | M01b |
| 7. Upload v3, disetujui, published menjadi v3 | M01b |
| 8. Folder, edit metadata, revisi dengan `copy_from_version_no`, cancel oleh manager | M02 |
| 9. Riwayat versi, riwayat approval, audit dokumen | M02 |
| 10. Pencarian dengan filter metadata | M03 |
| 11. Tes concurrency: dua keputusan bersamaan, satu menang, satu `409` | M02 |
