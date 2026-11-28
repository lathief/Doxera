# SYSTEM DESIGN — DOXERA

> **Doxera — Enterprise Document Management & Approval Platform**  
> **Version:** 1.0 (Design Baseline)  
> **Status:** Baseline rancangan v1.0. Workspace ini hanya berisi dokumentasi dan belum memiliki kode implementasi.  
> **Target:** Open-source backend portfolio — Middle Backend Developer  
> **Primary Stack:** Go, Gin, PostgreSQL, pgx, MinIO  
> **Architecture:** Modular Monolith + Clean Architecture (Controller → Usecase → Repository)

---

## 1. Executive Summary

Doxera adalah backend platform untuk menyimpan, mengelola, menelusuri, dan menyetujui dokumen internal perusahaan. Contoh pengguna: HR, Finance, Legal, Procurement, dan Operations. Setiap dokumen memiliki kepemilikan departemen, metadata, riwayat versi, dan audit trail. Versi dokumen dapat diajukan untuk persetujuan sebelum dipublikasikan.

**Masalah utama yang diselesaikan:**

1. Penyimpanan dokumen yang tersebar dan sulit diaudit.
2. Tidak jelasnya versi dokumen mana yang resmi / disetujui.
3. Risiko akses lintas departemen tanpa izin.
4. Approval via chat/email yang tidak memiliki status dan jejak keputusan.
5. Sulitnya mencari dokumen berdasarkan metadata.

**Prinsip desain:** business logic jelas, aman secara default, konsistensi data, testable, dan dapat dijalankan lokal menggunakan Docker Compose.

### 1.1 Product statement

> Doxera is a self-hosted document management and approval platform built with Go, providing secure storage, version control, role-based access, approval workflows, metadata search, and audit trails.

### 1.2 Scope v1.0 (wajib)

- Authentication: login, refresh token, logout, current user.
- Authorization: RBAC (role-permission) **dan** batasan departemen (resource scope).
- Folder: create, list, rename, soft-delete dengan validasi akses. Kedalaman maksimal 5 level.
- Document: upload, list, detail, edit metadata, download, soft-delete.
- User admin: ubah status/role dan reset password oleh admin.
- Versioning: membuat versi baru; melihat dan mengunduh riwayat versi.
- Approval: satu approver per pengajuan; submit, approve, reject, cancel, dan daftar task.
- Search: judul, kode dokumen, kategori/tag atau metadata, status; pagination.
- Audit: aktivitas sensitif dicatat dengan aktor, waktu, dan target.
- API: REST, Swagger/OpenAPI, Postman Collection.
- Engineering: unit test, integration test, logging, migration, Docker Compose, CI.

### 1.3 Non-goals v1.0

Tidak dibangun pada versi pertama: microservices, API gateway, Elasticsearch, OCR, digital signature legal, multi-tenant SaaS, workflow designer multi-step, share link publik, real-time collaboration, Kubernetes, HA cluster, atau event bus kompleks.

Fitur berikut juga di luar v1.0 dan tercatat di [backlog](docs/post-mvp.md): arsip/unarchive dokumen, `GET /roles`, pemindahan folder, dan `POST /me/password` (ganti password oleh user sendiri).

**Pengembangan opsional v1.1+:** email notification + background worker; kemudian OCR dan full-text isi file; retention policy; integrasi penyedia tanda tangan digital.

### 1.4 Asumsi produk

- Satu instalasi Doxera dipakai oleh **satu organisasi** dengan beberapa departemen.
- Setiap user mempunyai **satu departemen utama** untuk v1; admin sistem boleh melihat lintas departemen.
- Dokumen dimiliki satu departemen, dan tidak ada cross-department sharing pada v1.
- Satu dokumen dapat memiliki banyak versi, tetapi maksimal **satu approval pending** pada waktu yang sama.
- Satu approval request menunjuk **satu approver**. Multi-stage approval sengaja ditunda.
- File tidak boleh ditimpa; setiap versi disimpan sebagai object baru di MinIO.
- Viewer hanya mengakses versi yang sudah disetujui/published. Owner, approver, dan pihak berizin bisa mengakses versi draft/pending sesuai policy.

---

## 2. Goals, Acceptance Criteria, dan Non-Functional Requirements

### 2.1 Functional goals

| ID | Kebutuhan | Kriteria penerimaan singkat |
|---|---|---|
| FR-01 | Login | Kredensial valid mendapatkan access token dan refresh token |
| FR-02 | RBAC + department scope | User tidak bisa membaca/menulis dokumen departemen lain; admin sesuai policy |
| FR-03 | Upload | File tersimpan privat di MinIO dan metadata konsisten di PostgreSQL |
| FR-04 | Versioning | Versi baru bertambah berurutan, versi lama tetap immutable |
| FR-05 | Approval | Submit → Approve/Reject dengan status dan otorisasi valid |
| FR-06 | Published version | Dokumen yang sedang direvisi masih dapat menyediakan versi approved terakhir |
| FR-07 | Metadata search | Filter judul, kode, folder, departemen yang diizinkan, status, metadata |
| FR-08 | Audit | Semua perubahan penting dan akses file direkam |
| FR-09 | API docs | Swagger up-to-date, contoh request, Postman Collection tersedia |
| FR-10 | Testing | Business rule kritis terlindungi unit/integration test |

### 2.2 Non-functional targets (target engineering, bukan klaim benchmark)

| Area | Target v1 |
|---|---|
| Deployment | `docker compose up -d` untuk database, MinIO, API |
| File size | Maksimum default 25 MiB, dikonfigurasi lewat environment |
| File type | PDF, JPG/JPEG, PNG, DOCX (allowlist + deteksi konten) |
| Consistency | Transaksi PostgreSQL untuk perubahan state & audit; kompensasi jika object storage gagal |
| Security | Private bucket, JWT pendek umur, refresh token rotation, password hash, authz per-resource |
| Performance | Pagination wajib; indeks query penting; pengujian dengan dataset representatif |
| Observability | Request ID, structured logs, health/readiness endpoints |
| Reliability | Tidak boleh ada silent overwrite atau double approval |
| Portability | MinIO adapter dapat ditukar dengan S3-compatible storage |
| Maintainability | HTTP tidak bocor ke usecase; SQL tidak bocor ke controller |

---

## 3. Technology Stack

| Layer | Pilihan | Alasan |
|---|---|---|
| Language | Go (stable release yang dipin di `go.mod`) | Simpel, concurrency & tooling kuat |
| HTTP framework | Gin | Routing, middleware, validation |
| DBMS | PostgreSQL | ACID, FK, transaksi, JSONB, text search |
| PostgreSQL driver | pgx v5 / pgxpool | SQL eksplisit, transaksi mudah dikontrol |
| DB migration | golang-migrate | Schema versioning dan rollback |
| Object storage | MinIO via S3-compatible Go SDK | Penyimpanan binary di luar DB. Upstream MinIO tidak lagi dipelihara dan hanya berupa source, lihat ADR-003 |
| Authentication | JWT access token + refresh session di DB | Token membawa identitas dan `sid`. Status actor dan sesi dibaca dari DB pada setiap request, lihat ADR-007 |
| Password hashing | Argon2id | Password tidak disimpan plaintext |
| API documentation | swaggo/swag + Gin Swagger | Dokumentasi endpoint dapat digenerate |
| Logging | `log/slog` (JSON) | Structured logs tanpa dependency berat |
| Unit testing | `testing` + testify | Mock dependencies dan assertions |
| Integration testing | Go `testing`, Docker Compose/testcontainers | Uji repo, migrations, MinIO adapter |
| Deployment | Dockerfile multi-stage + Docker Compose | Reproducible local setup |
| CI | GitHub Actions | lint, test, build, migration check |

**Catatan:** pgx dipilih daripada ORM agar query, locking, dan transaction boundary mudah terlihat saat code review. GORM dapat dipakai bila diinginkan, tetapi satu proyek sebaiknya konsisten, bukan mencampur dua akses DB tanpa alasan.

---

## 4. High-Level Architecture

```mermaid
flowchart TD
    Client[Client / Swagger UI / Optional Frontend]
    Client --> Gin[Gin HTTP API]
    Gin --> MW[Middleware: Auth / RBAC context / Request ID]
    MW --> Ctrl[Controllers]
    Ctrl --> UC[Usecases / Business Rules]
    UC --> Domain[Domain Entities & Policies]
    UC --> RepoPort[Repository Interfaces]
    UC --> StoragePort[Object Storage Interface]
    RepoPort --> PG[PostgreSQL Repositories / pgx]
    StoragePort --> Minio[MinIO Adapter]
    PG --> DB[(PostgreSQL)]
    Minio --> S3[(MinIO Private Bucket)]
```

### 4.1 Design pattern

- **Controller:** parse path/query/body, request validation, user context, translate response/error ke HTTP. Tidak berisi SQL ataupun policy kompleks.
- **Usecase:** aturan bisnis; permission pada objek, state transition, transaksi lintas repository, kompensasi object storage, audit.
- **Repository:** query database, mapping row-domain, transaksi, row lock, pagination.
- **Storage adapter:** `Put/Get/Delete/Stat` object melalui MinIO; tidak mengenal aturan bisnis approval.
- **Domain:** entity, constant, status, dan aturan murni; tidak mengimpor Gin/pgx/MinIO SDK.
- **Middleware:** authentication, request ID, recovery, rate limit ringan (opsional), security headers.

**Dependency rule:** Controller → Usecase → Domain/Ports. Repository PostgreSQL dan adapter MinIO **mengimplementasikan interface yang didefinisikan di sisi usecase/port**, bukan sebaliknya. Main/bootstrap merakit implementasi (dependency injection manual).

### 4.2 Mengapa bukan microservices?

Doxera v1 belum membutuhkan deployment dan scaling independen. Modular monolith memudahkan transaksi, debugging, local run, dan testing; pemisahan module/domain tetap disiapkan apabila nanti sebagian capability harus dipisah.

### 4.3 Synchronous processing v1

Upload dan approval dilakukan via HTTP sinkron. Tidak perlu RabbitMQ/Redis pada v1. Email notification dan OCR baru boleh menggunakan worker pada tahap berikutnya, jika ada kebutuhan asynchronous yang nyata.

---

## 5. Modules dan Tanggung Jawab

| Module | Usecase utama | Entitas utama |
|---|---|---|
| Identity | Login (dengan throttle), refresh, logout, get profile, kelola user dan reset password oleh admin | User, RefreshSession |
| Authorization | Check permission & department scope | Role, Permission, UserRole |
| Department | List departments | Department |
| Folder | Create, rename, list tree, soft delete | Folder |
| Document | Create, update metadata, list/detail, soft delete | Document, DocumentMetadata |
| Version | Add new version, list versions, stream download | DocumentVersion |
| Approval | Submit, list tasks, approve, reject | ApprovalRequest |
| Search | Filter documents + metadata | Document + indexes |
| Audit | Append activity, query log (admin) | AuditLog |
| Platform | Health, config, errors, tracing identifiers | — |

### 5.1 Boundaries penting

- `DocumentUsecase` memanggil `DocumentRepository`, `VersionRepository`, `Storage`, `AuditRepository`, dan transaction manager jika diperlukan.
- `ApprovalUsecase` memakai `ApprovalRepository`, `DocumentRepository`, `VersionRepository`, `AuditRepository`, serta menjalankan transaction boundary yang sama.
- `SearchUsecase` membaca dokumen melalui query scoped by department; tidak boleh mengambil semua data lalu filter di memory.
- `FolderUsecase` memvalidasi bahwa parent folder dan dokumen berada dalam departemen yang sama.

---

## 6. Clean Architecture: Struktur Repository

> Pohon di bawah adalah **struktur target** setelah implementasi dimulai. Saat ini workspace hanya berisi dokumentasi (`README.md`, `SYSTEM_DESIGN.md`, `ROADMAP.md`, `AGENTS.md`, `SECURITY.md`, `CONTRIBUTING.md`, `CHANGELOG.md`, `.env.example`, dan folder `docs/`). Struktur `docs/` yang sebenarnya ada di bawah pohon.

```text
doxera/
├── cmd/
│   ├── api/
│   │   └── main.go
│   └── seed/
│       └── main.go
├── internal/
│   ├── config/
│   │   └── config.go
│   ├── domain/
│   │   ├── document.go
│   │   ├── document_version.go
│   │   ├── approval.go
│   │   ├── user.go
│   │   ├── folder.go
│   │   └── errors.go
│   ├── controller/
│   │   └── http/
│   │       ├── router.go
│   │       ├── auth_controller.go
│   │       ├── document_controller.go
│   │       ├── version_controller.go
│   │       ├── approval_controller.go
│   │       ├── folder_controller.go
│   │       ├── search_controller.go
│   │       ├── audit_controller.go
│   │       ├── dto/
│   │       └── response/
│   ├── usecase/
│   │   ├── port/
│   │   │   ├── repositories.go
│   │   │   ├── object_storage.go
│   │   │   ├── transaction.go
│   │   │   └── clock.go
│   │   ├── auth/
│   │   ├── document/
│   │   ├── approval/
│   │   ├── folder/
│   │   ├── search/
│   │   └── audit/
│   ├── repository/
│   │   └── postgres/
│   │       ├── document_repository.go
│   │       ├── version_repository.go
│   │       ├── approval_repository.go
│   │       ├── user_repository.go
│   │       ├── folder_repository.go
│   │       ├── audit_repository.go
│   │       └── tx_manager.go
│   ├── storage/
│   │   └── minio/
│   │       └── object_storage.go
│   ├── middleware/
│   │   ├── authentication.go
│   │   ├── request_id.go
│   │   ├── recovery.go
│   │   └── security.go
│   └── bootstrap/
│       └── dependencies.go
├── migrations/
│   ├── 000001_initial_schema.up.sql
│   └── 000001_initial_schema.down.sql
├── docs/                       # sudah ada, lihat docs/README.md
│   ├── getting-started/        # installation.md, quickstart.md
│   ├── guides/                 # autentikasi, versi, approval, folder, pencarian
│   ├── reference/              # api.md, configuration.md, database.md, errors.md
│   ├── operations/             # deployment, monitoring, security, troubleshooting
│   ├── ai/                     # implementation-plan, verification, decisions (ADR), worklog
│   ├── examples/               # contoh kontrak sintetis
│   └── postman/                # koleksi dan environment
├── .github/workflows/ci.yml
├── .env.example                # sudah ada sebagai template rancangan
├── .gitignore
├── .golangci.yml
├── Makefile
├── Dockerfile
├── compose.yaml
├── go.mod
├── SYSTEM_DESIGN.md            # sudah ada di root
└── README.md
```

**Aturan penempatan kode:**

1. Validasi format JSON/form dan HTTP status → `controller`.
2. Validasi bisnis seperti `self-approval forbidden` → `usecase`.
3. Statement SQL/locking → `repository/postgres`.
4. Path/object key, upload/download ke MinIO → `storage/minio` (penentuan immutable key dari usecase/port helper).
5. DTO HTTP jangan dipakai sebagai domain entity.
6. `context.Context` diteruskan Controller → Usecase → Repo/Storage.
7. `usecase` tidak pernah mengimpor `github.com/gin-gonic/gin`, `pgx`, atau MinIO SDK.

---

## 7. Data Model dan ERD

### 7.1 Core ERD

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
    DOCUMENTS ||--o{ DOCUMENT_METADATA : has
    DOCUMENTS ||--o{ APPROVAL_REQUESTS : submits
    DOCUMENT_VERSIONS ||--o{ APPROVAL_REQUESTS : targets
    USERS ||--o{ APPROVAL_REQUESTS : approves
    USERS ||--o{ REFRESH_SESSIONS : has
    USERS ||--o{ AUDIT_LOGS : acts
```

### 7.2 Tabel, kolom penting, dan constraint

| Table | Kolom inti | Aturan penting |
|---|---|---|
| `departments` | `id`, `code`, `name` | `code` unik |
| `users` | `id`, `department_id`, `email`, `password_hash`, `is_active`, `auth_version` | Email unik, FK department. Versi autentikasi bertambah saat kredensial lama dicabut |
| `roles` | `id`, `code`, `name` | `code` unik |
| `permissions` | `id`, `code` | `code` unik (contoh `documents.read`) |
| `user_roles` | `user_id`, `role_id` | composite PK |
| `role_permissions` | `role_id`, `permission_id` | composite PK |
| `folders` | `id`, `department_id`, `parent_id`, `name`, `deleted_at` | parent harus satu department |
| `documents` | `id`, `code`, `title`, `department_id`, `folder_id`, `owner_id`, `current_version_id`, `draft_revision`, `published_version_id`, `deleted_at` | code unik, soft delete. Pointer versi berupa composite FK `DEFERRABLE INITIALLY DEFERRED` |
| `document_versions` | `id`, `document_id`, `version_no`, `object_key`, `sha256`, `status`, `size_bytes` | unik `(document_id, version_no)`; object immutable |
| `document_metadata` | `id`, `document_id`, `key`, `value` | unik `(document_id, key)` |
| `upload_receipts` | actor, scope, key, hash, document/version ID, respons | Unik per actor/scope/key. Commit bersama upload dan audit |
| `approval_requests` | `id`, `document_id`, `version_id`, `approver_id`, `submitted_by`, `status`, `review_snapshot`, `decided_at` | Satu pending per dokumen dan satu hasil approve/reject per versi. Snapshot tetap setelah submit |
| `audit_logs` | `id`, `actor_id`, `action`, `resource_type`, `resource_id`, `details`, `request_id`, `created_at` | append-only untuk app account |
| `refresh_sessions` | `id`, `user_id`, `token_hash`, `auth_version`, `expires_at`, `revoked_at` | Satu ID tetap per login. Refresh mengganti hash pada row yang sama jika versi autentikasi masih cocok |

**Rekomendasi key:** PostgreSQL UUID untuk primary key, `timestamptz` untuk waktu, UTC dalam aplikasi, `bigint` untuk byte size, `jsonb` untuk detail audit.

### 7.3 Migration: contoh DDL inti

Blok berikut adalah **rancangan schema awal yang menyeluruh** untuk relasi identitas, folder, dokumen, versi, approval, metadata, audit, dan refresh session. Implementasi migration boleh dipecah beberapa file dengan urutan dependensi yang konsisten.

```sql
CREATE TABLE departments (
    id         uuid PRIMARY KEY,
    code       varchar(30) NOT NULL UNIQUE,
    name       varchar(120) NOT NULL,
    created_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE users (
    id            uuid PRIMARY KEY,
    department_id uuid NOT NULL REFERENCES departments(id),
    email         varchar(255) NOT NULL,
    full_name     varchar(160) NOT NULL,
    password_hash text NOT NULL,
    is_active     boolean NOT NULL DEFAULT true,
    auth_version  bigint NOT NULL DEFAULT 1 CHECK (auth_version > 0),
    created_at    timestamptz NOT NULL DEFAULT now(),
    updated_at    timestamptz NOT NULL DEFAULT now()
);
CREATE UNIQUE INDEX uq_users_email_ci ON users (lower(email));

CREATE TABLE roles (
    id   uuid PRIMARY KEY,
    code varchar(50) NOT NULL UNIQUE,
    name varchar(100) NOT NULL
);

CREATE TABLE permissions (
    id   uuid PRIMARY KEY,
    code varchar(100) NOT NULL UNIQUE
);

CREATE TABLE user_roles (
    user_id uuid NOT NULL REFERENCES users(id),
    role_id uuid NOT NULL REFERENCES roles(id),
    PRIMARY KEY (user_id, role_id)
);

CREATE TABLE role_permissions (
    role_id       uuid NOT NULL REFERENCES roles(id),
    permission_id uuid NOT NULL REFERENCES permissions(id),
    PRIMARY KEY (role_id, permission_id)
);

CREATE TABLE refresh_sessions (
    id         uuid PRIMARY KEY,
    user_id    uuid NOT NULL REFERENCES users(id),
    token_hash char(64) NOT NULL UNIQUE,
    auth_version bigint NOT NULL CHECK (auth_version > 0),
    expires_at timestamptz NOT NULL,
    revoked_at timestamptz,
    created_at timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX idx_refresh_sessions_user ON refresh_sessions(user_id);

CREATE TABLE folders (
    id            uuid PRIMARY KEY,
    department_id uuid NOT NULL REFERENCES departments(id),
    parent_id     uuid,
    name          varchar(160) NOT NULL,
    created_by    uuid NOT NULL REFERENCES users(id),
    deleted_at    timestamptz,
    created_at    timestamptz NOT NULL DEFAULT now(),
    updated_at    timestamptz NOT NULL DEFAULT now(),
    UNIQUE (department_id, id),
    FOREIGN KEY (department_id, parent_id)
        REFERENCES folders(department_id, id),
    CHECK (parent_id IS NULL OR parent_id <> id)
);
CREATE UNIQUE INDEX uq_root_folder_active_name
    ON folders(department_id, lower(name))
    WHERE parent_id IS NULL AND deleted_at IS NULL;
CREATE UNIQUE INDEX uq_child_folder_active_name
    ON folders(parent_id, lower(name))
    WHERE parent_id IS NOT NULL AND deleted_at IS NULL;

CREATE SEQUENCE document_code_seq AS bigint START WITH 1;

CREATE TABLE documents (
    id                   uuid PRIMARY KEY,
    code                 varchar(32) NOT NULL UNIQUE,
    title                varchar(255) NOT NULL,
    category             varchar(64) NOT NULL DEFAULT 'GENERAL',
    description          text,
    department_id        uuid NOT NULL REFERENCES departments(id),
    folder_id            uuid,
    owner_id             uuid NOT NULL REFERENCES users(id),
    current_version_id   uuid,
    draft_revision       bigint NOT NULL DEFAULT 1 CHECK (draft_revision > 0),
    published_version_id uuid,
    deleted_at           timestamptz,
    created_at           timestamptz NOT NULL DEFAULT now(),
    updated_at           timestamptz NOT NULL DEFAULT now(),
    CONSTRAINT fk_documents_folder_department FOREIGN KEY (department_id, folder_id)
        REFERENCES folders(department_id, id)
);

CREATE TABLE document_versions (
    id                uuid PRIMARY KEY,
    document_id       uuid NOT NULL REFERENCES documents(id),
    version_no        integer NOT NULL CHECK (version_no > 0),
    original_filename varchar(255) NOT NULL,
    object_key        text NOT NULL UNIQUE,
    mime_type         varchar(120) NOT NULL,
    size_bytes        bigint NOT NULL CHECK (size_bytes > 0),
    sha256            char(64) NOT NULL,
    status            varchar(24) NOT NULL DEFAULT 'DRAFT'
                      CHECK (status IN ('DRAFT','PENDING_APPROVAL','APPROVED','REJECTED')),
    created_by        uuid NOT NULL REFERENCES users(id),
    created_at        timestamptz NOT NULL DEFAULT now(),
    UNIQUE (document_id, version_no),
    UNIQUE (document_id, id)
);

-- Composite FK memastikan version yang ditunjuk milik document yang sama.
-- DEFERRABLE INITIALLY DEFERRED: dokumen dan versi pertama saling menunjuk,
-- jadi FK pointer baru diperiksa saat COMMIT (lihat urutan insert di bawah).
ALTER TABLE documents
    ADD CONSTRAINT fk_documents_current_version
    FOREIGN KEY (id, current_version_id)
    REFERENCES document_versions (document_id, id)
    DEFERRABLE INITIALLY DEFERRED;

ALTER TABLE documents
    ADD CONSTRAINT fk_documents_published_version
    FOREIGN KEY (id, published_version_id)
    REFERENCES document_versions (document_id, id)
    DEFERRABLE INITIALLY DEFERRED;

CREATE TABLE upload_receipts (
    actor_id          uuid NOT NULL REFERENCES users(id),
    upload_scope      varchar(64) COLLATE "C" NOT NULL,
    idempotency_key   varchar(128) COLLATE "C" NOT NULL,
    request_sha256    char(64) NOT NULL,
    document_id       uuid NOT NULL,
    version_id        uuid NOT NULL,
    response_data     jsonb NOT NULL,
    created_at        timestamptz NOT NULL DEFAULT now(),
    PRIMARY KEY (actor_id, upload_scope, idempotency_key),
    FOREIGN KEY (document_id, version_id)
        REFERENCES document_versions(document_id, id)
);

CREATE TABLE document_metadata (
    id          uuid PRIMARY KEY,
    document_id uuid NOT NULL REFERENCES documents(id),
    key         varchar(80) NOT NULL,
    value       text NOT NULL,
    created_at  timestamptz NOT NULL DEFAULT now(),
    updated_at  timestamptz NOT NULL DEFAULT now(),
    UNIQUE (document_id, key)
);

CREATE TABLE approval_requests (
    id           uuid PRIMARY KEY,
    document_id  uuid NOT NULL REFERENCES documents(id),
    version_id   uuid NOT NULL,
    approver_id  uuid NOT NULL REFERENCES users(id),
    submitted_by uuid NOT NULL REFERENCES users(id),
    status       varchar(24) NOT NULL
                 CHECK (status IN ('PENDING','APPROVED','REJECTED','CANCELLED')),
    comment      text,
    review_snapshot jsonb NOT NULL CHECK (jsonb_typeof(review_snapshot) = 'object'),
    decided_by   uuid REFERENCES users(id),
    decided_at   timestamptz,
    created_at   timestamptz NOT NULL DEFAULT now(),
    CHECK (approver_id <> submitted_by),
    FOREIGN KEY (document_id, version_id)
        REFERENCES document_versions(document_id, id)
);

CREATE UNIQUE INDEX uq_approval_one_pending_per_document
    ON approval_requests(document_id)
    WHERE status = 'PENDING';
CREATE UNIQUE INDEX uq_approval_one_terminal_per_version
    ON approval_requests(document_id, version_id)
    WHERE status IN ('APPROVED', 'REJECTED');

CREATE TABLE audit_logs (
    id            uuid PRIMARY KEY,
    actor_id      uuid REFERENCES users(id),
    action        varchar(80) NOT NULL,
    resource_type varchar(40) NOT NULL,
    resource_id   uuid,
    details       jsonb NOT NULL DEFAULT '{}'::jsonb,
    request_id    varchar(100),
    ip_address    inet,
    user_agent    text,
    created_at    timestamptz NOT NULL DEFAULT now()
);

CREATE INDEX idx_documents_department_created
    ON documents(department_id, created_at DESC, id DESC)
    WHERE deleted_at IS NULL;
CREATE INDEX idx_documents_owner ON documents(owner_id);
CREATE INDEX idx_documents_folder
    ON documents(folder_id) WHERE folder_id IS NOT NULL;
CREATE INDEX idx_approval_document
    ON approval_requests(document_id, created_at DESC);
CREATE INDEX idx_refresh_sessions_expiry ON refresh_sessions(expires_at);
CREATE INDEX idx_audit_time ON audit_logs(created_at DESC, id DESC);
CREATE INDEX idx_audit_actor_time ON audit_logs(actor_id, created_at DESC);
CREATE INDEX idx_approval_assignee_status
    ON approval_requests(approver_id, status, created_at DESC);
CREATE INDEX idx_metadata_key_value
    ON document_metadata(key, value);
CREATE INDEX idx_audit_resource_time
    ON audit_logs(resource_type, resource_id, created_at DESC);

GRANT INSERT, SELECT ON TABLE public.audit_logs TO doxera_api;
```

**Migrations lanjutan:** seed roles dan permissions secara idempotent; tambahkan tes migration up/down pada database disposable. Composite FK menerapkan kesesuaian departemen folder dan dokumen. Kesesuaian departemen serta akses approver diverifikasi di use case pada submit dan keputusan. Saat membuat dokumen, ambil `nextval('document_code_seq')` dan format sebagai `DOX-` ditambah angka yang dipad hingga minimal enam digit. Nilai lebih panjang tidak dipotong. Kode dibuat server, disimpan bersama dokumen, dan tetap sama pada upload revisi serta retry. Sequence boleh melompati nomor saat rollback. Pastikan `current_version_id` dan `published_version_id` tidak kosong setelah upload/approval pada jalur bisnis yang mewajibkannya. Constraint folder mencegah self-parent langsung. Fitur pemindahan folder tidak ada di v1.0 (backlog), jadi siklus tidak dapat terbentuk lewat API v1.0. Kedalaman maksimal 5 level diperiksa di usecase.

**Urutan insert untuk dokumen baru (satu transaksi):** (1) `documents` dengan `current_version_id` terisi dan `published_version_id` kosong, FK pointer ditunda sampai COMMIT; (2) `document_versions`; (3) `document_metadata`; (4) `upload_receipts`; (5) `audit_logs`. Revisi memakai urutan serupa: lock `documents`, insert `document_versions`, lalu `UPDATE documents` untuk memindahkan pointer, menaikkan `draft_revision`, dan mengisi receipt serta audit. Jika `COMMIT` menemukan pointer yang tidak valid, seluruh transaksi gagal.

### 7.4 Perbedaan `current_version` dan `published_version`

Inilah aturan terpenting untuk menghindari perilaku DMS yang keliru.

- `current_version_id`: versi paling baru (bisa masih draft, pending, rejected, atau approved).
- `published_version_id`: versi terakhir yang **sudah approved**. Bisa `NULL` jika belum pernah disetujui.
- Ketika versi baru diunggah, pindahkan `current_version_id` dan naikkan `draft_revision` di bawah lock dokumen. Published tetap menunjuk versi sebelumnya.
- Saat approval sukses, status versi menjadi `APPROVED` dan `published_version_id` menunjuk versi itu.
- Saat reject, status current version menjadi `REJECTED` dan `published_version_id` tidak berubah.
- Dokumen yang di-soft-delete tidak dapat diubah atau diakses normal. Arsip dokumen berada di backlog, bukan v1.0.
- Upload revisi diizinkan saat current masih `DRAFT`. Draft lama tetap berstatus `DRAFT` di riwayat, tidak lagi current, dan tidak dapat diajukan karena submit hanya menerima current draft. Tidak ada status baru untuk draft yang tergantikan.

Contoh:

| Peristiwa | Latest | Published |
|---|---|---|
| Upload awal | v1 `DRAFT` | `NULL` |
| Submit v1 | v1 `PENDING_APPROVAL` | `NULL` |
| Approve v1 | v1 `APPROVED` | v1 |
| Upload revisi | v2 `DRAFT` | v1 |
| Reject v2 | v2 `REJECTED` | v1 |
| Upload perbaikan | v3 `DRAFT` | v1 |
| Approve v3 | v3 `APPROVED` | v3 |

---

## 8. Authentication & Authorization

### 8.1 Authentication

- `POST /auth/login` menerima email + password.
- Password hash menggunakan Argon2id dengan parameter yang ditetapkan/diuji, plus salt acak; never log password. Kebijakan password: panjang 12–128 karakter, tanpa aturan komposisi, dan ditolak bila sama dengan email. Kebijakan yang sama berlaku pada create user dan reset password.
- **Throttle login:** server menghitung login gagal di memori per instance dengan kunci kombinasi IP klien dan email (lowercase). Setelah `LOGIN_MAX_ATTEMPTS` gagal dalam `LOGIN_WINDOW`, login berikutnya untuk kunci itu ditolak `429 LOGIN_RATE_LIMITED` sampai jendela berakhir, tanpa memeriksa password. Login sukses menghapus hitungan kunci itu. IP berasal dari koneksi langsung atau trusted proxy yang dikonfigurasi. Karena hitungan hanya di memori, nilainya hilang saat restart dan tidak dibagi antar instance. Ini batasan v1.0. Event `AUTH_LOGIN_FAILED` tetap dicatat.
- Access JWT berumur pendek (misalnya 15 menit) berisi `sub`, `sid`, `av`, `exp`, `iat`, `jti`. Claim `av` adalah nilai `users.auth_version` saat token terbit. `sid` adalah UUID row `refresh_sessions` yang dibuat saat login. JWT membuktikan identitas dan masa berlaku token. Pada setiap request yang dilindungi, validasi token lalu muat user aktif, departemen, role, dan permission terbaru dari PostgreSQL. Claim role atau department tidak menjadi sumber otorisasi. Query yang sama memuat sesi `sid` milik `sub`. Jika user hilang/nonaktif, `av` hilang/tidak cocok, atau sesi tidak ada, sudah `revoked_at`, atau sudah melewati `expires_at` (waktu PostgreSQL), kembalikan `401`. Jika lookup gagal karena DB, kembalikan `503` tanpa fallback ke claim. Karena itu logout langsung efektif untuk access token dari sesi tersebut, dan JWT berfungsi sebagai pembawa identitas dan `sid` (lihat ADR-007).
- Login membuat satu row sesi dengan UUID stabil, `auth_version` actor, dan masa berlaku absolut sesuai `JWT_REFRESH_TTL`. Verifikasi hash password sebelum membuka transaksi, lalu lock user dan cek ulang status, hash password, serta versi autentikasi sebelum membuat sesi. Refresh token berupa token acak kuat dan hanya hash yang disimpan. Refresh menerima token di body, menemukan sesi dari hash, lalu lock user → sesi. Setelah lock, cek ulang hash token, status user, kecocokan `auth_version`, `revoked_at`, dan expiry menurut waktu PostgreSQL. Ganti hash pada row yang sama dan terbitkan access JWT dengan `sid` dan `av` yang sama setelah commit. Refresh mempertahankan expiry sesi.
- `POST /auth/logout` memakai access JWT bearer dan body kosong. Cari sesi berdasarkan pasangan `sid` dan `sub` yang tervalidasi. Pakai urutan lock user → sesi seperti refresh, validasi `av` kembali, dan isi `revoked_at` sekali, dan kembalikan `204` setelah revoke commit. Sesi yang sudah dicabut atau tidak ada adalah no-op dengan `204` untuk JWT valid. Request tidak menerima ID sesi dari body. Setelah revoke commit, access token dari sesi itu ditolak `401` pada request berikutnya karena pemeriksaan `sid` di atas. Download yang sudah mulai streaming tidak diputus.
- Jika refresh menang dulu, logout tetap mencabut sesi yang menyimpan hash barunya. Jika logout menang dulu, refresh ditolak dengan `401` karena `revoked_at` sudah terisi. Setelah logout commit, token refresh apa pun dari sesi itu tidak dapat dipakai. Sesi login lain tetap berlaku.
- User nonaktif tidak boleh login, refresh, atau memakai access token pada request berikutnya. Perubahan akun yang telah commit berlaku pada request dilindungi berikutnya, walau JWT belum kedaluwarsa. Operasi sensitif yang memutasi resource memeriksa kembali status, versi autentikasi, dan permission yang relevan dalam transaksi. Download yang sudah diotorisasi dan mulai streaming mengikuti hasil keputusan saat stream dimulai.
- Reset password dilakukan admin lewat `POST /users/:id/password-reset` (permission `users.manage`) dengan body `{"new_password": "..."}`. Respons `204`. Ganti password oleh user sendiri (`POST /me/password`) berada di backlog.
- Saat akun dinonaktifkan atau password direset, lock row user terlebih dahulu, naikkan `auth_version`, cabut semua refresh session aktif, dan simpan audit perubahan dalam satu transaksi. Reaktivasi mempertahankan versi autentikasi terbaru, sehingga access dan refresh token lama tetap ditolak. Perubahan role atau departemen mengikuti pemeriksaan izin terkini. Logout biasa tetap mencabut satu sesi.
- Bootstrap admin melalui seed/CLI (`cmd/seed`, `make seed`), **bukan** endpoint public register. Password akun seed berasal dari environment: `SEED_ADMIN_PASSWORD` untuk admin dan `SEED_DEMO_PASSWORD` untuk akun demo. Seed menolak berjalan dan keluar nonnol bila nilai kosong atau tidak memenuhi kebijakan password. Akun demo (`*.doxera.local`) hanya dibuat saat `APP_ENV=development`. Di lingkungan lain seed hanya membuat admin, dan hanya jika `SEED_ADMIN_PASSWORD` terisi. Tidak ada password default di repositori.

### 8.2 Roles

| Role | Cakupan utama |
|---|---|
| `SYSTEM_ADMIN` | Kelola sistem, user, role, seluruh departemen (audit tetap berlaku) |
| `DEPT_MANAGER` | Kelola dokumen departemen; approve bila punya permission |
| `CONTRIBUTOR` | Upload, edit milik sendiri, submit approval |
| `APPROVER` | Review dan approve/reject assignment pada departemen yang sama |
| `VIEWER` | Baca/unduh versi published dokumen departemennya |

Daftar permission v1.0: `documents.create`, `documents.read`, `documents.download`, `documents.update`, `documents.delete`, `versions.create`, `versions.read_unpublished`, `approvals.submit`, `approvals.review`, `approvals.cancel`, `folders.manage`, `users.read`, `users.manage`, `audit.read`.

`documents.read` mengizinkan melihat metadata dan proyeksi dokumen. `documents.download` mengizinkan mengunduh file dari versi yang sudah terlihat. Versi selain pointer published tetap memerlukan `versions.read_unpublished`. `users.read` mengizinkan `GET /users` biasa. Mode direktori approver memakai `approvals.submit`.

Seed role → permission (diterapkan idempotent):

| Permission | ADMIN | MANAGER | CONTRIBUTOR | APPROVER | VIEWER |
|---|---|---|---|---|---|
| `documents.read`, `documents.download` | Ya | Ya | Ya | Ya | Ya |
| `documents.create`, `versions.create`, `documents.update` | Ya | Ya | Ya | Tidak | Tidak |
| `documents.delete`, `folders.manage` | Ya | Ya | Tidak | Tidak | Tidak |
| `versions.read_unpublished` | Ya | Ya | Ya | Ya | Tidak |
| `approvals.submit` | Ya | Ya | Ya | Tidak | Tidak |
| `approvals.review` | Ya | Ya | Tidak | Ya | Tidak |
| `approvals.cancel` | Ya | Ya | Ya | Tidak | Tidak |
| `users.read` | Ya | Ya | Tidak | Tidak | Tidak |
| `users.manage`, `audit.read` | Ya | Tidak | Tidak | Tidak | Tidak |

ADMIN = `SYSTEM_ADMIN`, MANAGER = `DEPT_MANAGER`. Hak yang diberikan permission tetap dibatasi scope resource dan aturan review independen di §8.3. `approvals.cancel` pada CONTRIBUTOR hanya berlaku untuk request yang ia ajukan.

### 8.3 Authorization berlapis

Setiap endpoint wajib melalui dua pemeriksaan:

1. **Action permission**: apakah user memiliki `documents.read` atau `approvals.review`?
2. **Resource scope**: apakah dokumen berada di `department_id` yang diizinkan, apakah user owner/assigned approver, dan apakah versi yang diminta published?

**Penting:** `role=APPROVER` saja tidak otomatis boleh approve **semua** dokumen. Approval memerlukan penugasan pada request tersebut dan review independen. Approver harus aktif dan punya `approvals.review` dalam departemen dokumen. Pengaju, owner dokumen, dan pembuat versi dikecualikan, termasuk jika mereka memegang role admin.

Contoh matriks perilaku:

| Operasi | Contributor | Assigned Approver | Viewer | System Admin |
|---|---|---|---|---|
| Upload baru di departemen sendiri | Ya | Sesuai permission | Tidak | Ya |
| Lihat dokumen published departemen sendiri | Ya | Ya | Ya | Ya |
| Lihat draft milik orang lain | Tidak, kecuali diberi policy | Jika assigned | Tidak | Ya |
| Upload versi pada dokumen | Owner + permission | Sesuai permission | Tidak | Ya |
| Approve request | Tidak | Ya, jika memenuhi aturan review independen | Tidak | Jika assigned dan memenuhi aturan review independen |
| Lihat audit semua departemen | Tidak | Tidak | Tidak | Ya |

Implementasi harus memeriksa scope di query repository untuk list/search serta memeriksa resource saat detail/download/update. Untuk versi selain pointer published, syaratnya adalah `versions.read_unpublished` dan relasi akses ke versi itu: owner, approver yang ditugaskan pada versi tersebut, manager dokumen di departemennya, atau system admin dengan permission global. Role atau assignment pada versi lain tidak cukup. Request `CANCELLED` tidak memberi akses berdasarkan assignment. Gunakan predikat yang sama pada proyeksi dan filter (§12).

**Visibilitas approval.** Sebuah approval request hanya terlihat oleh (a) pengaju request, (b) approver yang ditugaskan pada request itu, (c) manager departemen dokumen, dan (d) system admin dengan scope global. Pihak lain, termasuk approver lama yang request-nya `CANCELLED` dan viewer yang melihat dokumennya, menerima `404 NOT_FOUND` yang identik dengan request yang tidak ada. `403 APPROVAL_NOT_ASSIGNED` hanya untuk pihak yang terlihat (pengaju, manager, admin) tetapi bukan approver yang ditugaskan ketika mencoba approve atau reject. Pengaju yang bukan manager dan mencoba approve atau reject juga mendapat `403 APPROVAL_NOT_ASSIGNED`. Komentar dan alasan keputusan hanya muncul pada respons untuk pihak yang terlihat.

---

## 9. Document Storage & File Lifecycle

### 9.1 Storage model

- PostgreSQL menyimpan **metadata**, **status**, **hash file**, dan **object key**.
- MinIO menyimpan binary file; bucket `doxera-documents` bersifat **private**.
- Object key memakai UUID agar immutable, contoh:

```text
documents/{document_id}/versions/{version_id}/original
```

`original_filename` disimpan sebagai metadata display/download, **tidak** dipakai menyusun object key. Hal ini menghindari path traversal dan nama file yang menimpa object lain.

### 9.2 Upload file baru (MVP API proxy)

```mermaid
sequenceDiagram
    participant C as Client
    participant H as Gin Controller
    participant U as Document Usecase
    participant S as MinIO Adapter
    participant D as PostgreSQL
    C->>H: POST /documents (multipart)
    H->>H: Validasi request & ukuran
    H->>U: CreateDocument(ctx, actor, input, file)
    U->>U: Cek permission, folder, MIME, SHA256
    U->>S: PutObject(key unik, stream)
    S-->>U: Success
    U->>D: BEGIN; insert document + version + audit + upload receipt; COMMIT
    alt Transaksi berhasil
        U-->>H: Document created
        H-->>C: 201 Created
    else Rollback terkonfirmasi
        U->>S: DeleteObject object baru, best effort
        U-->>H: Typed error
    else Hasil commit belum diketahui
        U->>D: Cek referensi melalui PostgreSQL primary
        U-->>H: Sukses jika terbukti, atau UPLOAD_COMMIT_UNKNOWN
    end
```

#### Batas upload dan staging

- Terapkan untuk upload dokumen dan revisi. `MAX_UPLOAD_BYTES` membatasi byte dari satu part file, dengan default 25 MiB. `MAX_UPLOAD_REQUEST_BYTES` membatasi seluruh body multipart, termasuk framing, field, dan header part, dengan default 26 MiB. Konfigurasi harus positif dan batas request harus lebih besar daripada batas file.
- Setelah auth dan pemeriksaan awal, ambil slot upload per instance sebelum membaca body atau membuat file temporer. `MAX_CONCURRENT_UPLOADS` default `4`. Jika slot penuh, kembalikan `429 UPLOAD_CAPACITY_EXCEEDED` tanpa membuat file staging, object, atau row DB. Lepaskan slot setelah cleanup, termasuk saat client membatalkan request.
- Batasi stream body pada reader, termasuk request chunked atau tanpa `Content-Length`. Parse satu part file secara bertahap. Batasi byte file sebelum menulis ke file temporer privat, lalu cek signature dan hitung SHA-256. Batas file atau request terlampaui menghasilkan `413 FILE_TOO_LARGE` tanpa PutObject atau perubahan DB. File tepat pada batas diterima bila total multipart masih dalam batas request.
- Hapus file temporer pada sukses, error, dan pembatalan. Cleanup lokal tetap dijalankan jika context request sudah batal. Default membatasi staging file aktif hingga empat kali 25 MiB per instance. Pantau error cleanup dan sisa ruang staging karena crash atau kegagalan disk dapat meninggalkan file.

### 9.3 Konsistensi PostgreSQL dan MinIO

PostgreSQL dan MinIO **tidak mempunyai satu transaksi ACID bersama**. Jangan mengklaim `BEGIN/ROLLBACK` DB juga me-rollback object di MinIO.

Strategi MVP:

1. Validasi akses dan isi request.
2. Generate document/version UUID & unique object key.
3. Upload ke MinIO.
4. Simpan document, version, pointer, audit, dan receipt idempotensi dalam **satu transaksi PostgreSQL**.
5. Jika rollback terkonfirmasi atau commit belum pernah dikirim, upayakan hapus hanya object baru. Log kegagalan cleanup dengan korelasi versi dan request. Jangan menghapus object lama pada soft delete.
6. Jika hasil commit tidak pasti (misalnya koneksi terputus setelah mengirim COMMIT), jangan hapus object. Periksa PostgreSQL primary dengan context baru yang berbatas waktu, memakai receipt serta pasangan `version_id` dan `object_key`. Jika hasil commit terbukti, kembalikan respons sukses yang tersimpan. Jika tidak dapat dipastikan, simpan object, log korelasi, dan kembalikan `503 UPLOAD_COMMIT_UNKNOWN`. Satu kali read tanpa row belum membuktikan rollback saat commit bisa masih diproses.
7. Penanganan rollback dan hasil commit tidak pasti wajib sejak M01 untuk upload awal dan dipakai ulang pada upload revisi. M03 menambahkan alat deteksi dan laporan reconciliation read-only. Object tanpa referensi baru dapat dihapus melalui prosedur operasi setelah dipastikan upload dan transaksi tidak lagi aktif serta tidak ada referensi DB. Masa aman membantu memilih kandidat, tetapi tidak cukup sebagai bukti untuk delete otomatis.

#### Idempotensi upload

`POST /documents` dan `POST /documents/:id/versions` mewajibkan `Idempotency-Key` sepanjang 1–128 karakter ASCII tercetak tanpa spasi. Key bersifat case-sensitive. Scope adalah actor dari auth dan `create` untuk dokumen baru atau `document:<uuid>` untuk revisi, dengan UUID dokumen target. Kolom `upload_scope` berukuran `varchar(64)` (`document:` ditambah 36 karakter UUID = 45 karakter). Key kosong atau invalid menghasilkan `400 VALIDATION_ERROR`.

1. Validasi autentikasi dan izin upload, lalu hitung hash dari SHA-256 byte file dan field upload yang sudah dinormalisasi, termasuk nama file display, MIME tervalidasi, dan metadata. Bentuk satu encoding JSON deterministik dengan nama field/metadata terurut, default efektif yang sama dengan insert, dan `null` untuk folder yang tidak disediakan. Abaikan boundary multipart.
2. Periksa receipt yang sudah commit sebelum PutObject. Jika lookup primary gagal, hentikan sebelum membuat object dan kembalikan `503`. Jika hash cocok, periksa akses terkini ke dokumen dan versi hasil, lalu kembalikan `201` dengan `data` asli dan request ID baru. `draft_revision` dalam receipt adalah nilai saat upload; baca detail kembali jika akan mengajukan draft yang telah berubah. Lakukan pemeriksaan receipt sebelum syarat mutasi seperti current pending, agar retry yang berizin tetap menemukan hasil lama. Jika hash berbeda, kembalikan `409 UPLOAD_IDEMPOTENCY_CONFLICT`, tanpa object, versi, atau audit tambahan.
3. Untuk pekerjaan baru, gunakan UUID object unik per percobaan. Pada upload revisi, periksa receipt lagi setelah lock document dan sebelum mengecek syarat mutasi. Jika receipt pemenang sudah ada, akhiri percobaan tanpa menambah versi dan bersihkan object baru hanya saat rollback terkonfirmasi. Insert receipt dengan ID dan `data` hasil dalam transaksi metadata dan audit. Constraint unik menjamin hanya satu pemenang. Pada tabrakan receipt, rollback transaksi yang kalah, lakukan cleanup hanya pada object milik percobaan itu jika rollback terkonfirmasi, lalu baca receipt pemenang dari primary dan terapkan aturan hash/akses yang sama.
4. Setelah timeout atau `UPLOAD_COMMIT_UNKNOWN`, client mengulang request dengan key dan file/field yang sama. Jika commit awal berhasil, receipt memungkinkan client mendapatkan ID tanpa membuat dokumen/revisi kedua. Jika belum ada commit durable, retry dapat menjadi pemenang. Jangan purge receipt atau memakai ulang key untuk upload logis lain pada v1.0.

### 9.4 Version upload

- Endpoint menambah versi hanya untuk dokumen yang aktif (belum di-soft-delete).
- Tidak boleh membuat versi baru saat `current_version.status == PENDING_APPROVAL`.
- Upload diizinkan saat current berstatus `DRAFT`, `APPROVED`, atau `REJECTED`. Jika current masih `DRAFT`, versi baru menggantikannya sebagai current dan `draft_revision` naik. Draft lama tetap `DRAFT` di riwayat, tidak dapat diajukan, dan hanya terlihat oleh actor yang berizin melihat versi non-published. Cara memperbaiki file draft yang salah adalah mengunggah revisi baru.
- Ambil row lock `SELECT ... FROM documents WHERE id = $1 FOR UPDATE` dalam transaksi, lalu tentukan `MAX(version_no)+1` atau berdasar current version; unik `(document_id, version_no)` tetap menjadi final guard.
- Object key version UUID dibuat sebelum upload; jika concurrent request saling berebut, transaksi konflik/guard dapat membuat object orphan yang perlu compensation.
- Semua versi immutable, upload revisi selalu membuat row/object baru.
- Checksum SHA-256 untuk integritas; verifikasi bila diperlukan saat download atau audit.

### 9.5 Download

- `GET /documents/:id/download` secara default mengunduh `published_version_id`.
- Untuk unduhan default, pertama tentukan apakah dokumen terlihat. Dokumen tidak ada atau tidak terlihat menghasilkan `404 DOCUMENT_NOT_FOUND`. Jika dokumen terlihat tetapi actor tidak memiliki permission `documents.download`, kembalikan `403 FORBIDDEN`. Hanya actor yang berizin mengunduh pada dokumen yang terlihat menerima `409 DOCUMENT_NOT_PUBLISHED` ketika pointer published kosong.
- `GET /documents/:id/versions/:versionNo/download` memakai izin pada versi yang diminta. Versi tidak ada atau tidak terlihat menghasilkan `404 DOCUMENT_NOT_FOUND` dengan bentuk error yang sama untuk keduanya. Actor yang boleh melihat versi tetapi tidak memiliki `documents.download` mendapat `403`.
- V1 menggunakan streaming dari API (bukan URL MinIO public) agar authz dapat diverifikasi dan audit dicatat.
- Atur `Content-Disposition: attachment` dan filename yang disanitasi, MIME allowlist, `X-Content-Type-Options: nosniff`.
- Setelah otorisasi, buka object dan baca awal stream dengan buffer kecil. Baca hingga `min(4096, size_bytes)` dari stream yang sama sebelum menulis header sukses atau audit `DOCUMENT_DOWNLOAD_STARTED`. Handle dari MinIO saja belum membuktikan bahwa pembacaan berhasil. Jika object hilang atau pembacaan awal gagal, tutup stream dan kembalikan `503 STORAGE_UNAVAILABLE` tanpa audit `STARTED`.
- Setelah pembacaan awal berhasil, simpan `DOCUMENT_DOWNLOAD_STARTED` dalam transaksi pendek dengan timeout dan tunggu hasil commit. Berlaku untuk unduhan published maupun nomor versi eksplisit. Jika insert gagal, timeout, atau commit tidak dapat dikonfirmasi, tutup stream dan balas `503 AUDIT_UNAVAILABLE` tanpa header unduhan atau byte file. Setelah commit dikonfirmasi, tulis buffer awal dan teruskan sisa stream yang sama. Lepaskan transaksi sebelum streaming. Event mencatat otorisasi dan awal pengiriman yang disiapkan; kegagalan atau disconnect selama transfer dicatat terpisah.

### 9.6 Security controls untuk file

- Bucket **private**, kredensial MinIO hanya di server.
- TLS pada deployment non-local, least-privilege service user.
- Batasi file type dengan extension **dan** content inspection; validasi DOCX sebagai container ZIP/Office yang wajar.
- Jangan mengeksekusi atau merender file user di sisi server.
- Sanitasi nama file untuk header output; jangan percaya `original_filename`.
- Antivirus scanning dapat ditambahkan sebagai milestone hardening; sebelum itu nyatakan risiko file berbahaya dalam dokumentasi.
- Hindari memasukkan isi dokumen atau kredensial ke log.

---

## 10. Approval Workflow (Single-Step)

### 10.1 State machine

```mermaid
stateDiagram-v2
    [*] --> DRAFT: Upload version
    DRAFT --> PENDING_APPROVAL: Submit
    PENDING_APPROVAL --> APPROVED: Approver approves
    PENDING_APPROVAL --> REJECTED: Approver rejects
    PENDING_APPROVAL --> DRAFT: Authorized actor cancels request
    APPROVED --> [*]: Published version
    REJECTED --> [*]: New version needed
```

**Aturan:** status terdapat pada `document_versions`; status approval request tersimpan terpisah. `documents` tidak perlu memiliki field status yang menduplikasi state versi. Status yang tampil kepada pengguna berasal dari versi yang terlihat menurut proyeksi §12.

### 10.2 Submit for approval

Input mencakup `document_id` dari path, serta `version_id`, integer positif `draft_revision`, `approver_id`, dan `message` opsional dari JSON.

Syarat:

1. User memiliki `approvals.submit`, berada pada department yang sama, dan merupakan owner/authorized editor.
2. Setelah lock document, `version_id` dan `draft_revision` harus sama dengan current version dan revision yang tersimpan. Jika pasangan berubah, kembalikan `409 VERSION_CONFLICT`. Versi itu harus berstatus `DRAFT`.
3. Tidak ada approval request `PENDING` untuk dokumen ini.
4. Target approver aktif, memiliki `approvals.review`, satu departemen dengan dokumen, dan berbeda dari pengaju, owner dokumen, serta `created_by` pada versi target. Tolak kandidat yang gagal memenuhi aturan review independen dengan `403 FORBIDDEN` setelah akses dokumen diverifikasi.
5. Dokumen aktif (belum di-soft-delete).
6. Hanya current draft yang dapat diajukan. Draft lama yang sudah tergantikan upload revisi menghasilkan `409 VERSION_CONFLICT`.

Dalam satu transaksi: lock **document → version**. Periksa ulang akses, state dokumen, pasangan ID current dan revision, kelayakan approver, serta syarat pending di bawah lock document. Salin `title`, `description`, `category`, `metadata`, dan SHA-256 dari file versi yang dituju ke `approval_requests.review_snapshot`. Buat request `PENDING` untuk `version_id` tersebut, update version ke `PENDING_APPROVAL`, dan insert audit `APPROVAL_SUBMITTED`. Request stale tidak membuat approval atau audit sukses. Reviewer membaca snapshot request dan file versi eksplisit.

### 10.3 Approve

Syarat setelah lock: dokumen aktif, actor = `approval_requests.approver_id`, actor aktif dengan izin review di departemen yang sesuai, versi target masih current dan `PENDING_APPROVAL`, request masih `PENDING`, serta actor berbeda dari pengaju, owner dokumen, dan pembuat versi target. Approve dan reject memakai predikat yang sama. Visibilitas request mengikuti §8.3: pihak yang tidak terlihat mendapat `404 NOT_FOUND`, dan pihak terlihat yang bukan approver ditugaskan mendapat `403 APPROVAL_NOT_ASSIGNED`.

Dalam satu transaksi: baca `document_id` dari request, kemudian lock **document → approval request → version** dalam urutan tetap pada seluruh mutation terkait. Ubah request menjadi `APPROVED`, ubah version ke `APPROVED`, update `documents.published_version_id`, dan insert audit. `decided_at` harus diisi. Snapshot pada request yang berhasil approve menjadi sumber judul, deskripsi, kategori, dan metadata published. Keputusan mempertahankan snapshot yang disimpan saat submit.

### 10.4 Reject

Mirip approve, tetapi update status request dan version `REJECTED`, wajib isi alasan (`comment`), dan `published_version_id` **tidak berubah**. Untuk perbaikan, uploader membuat versi baru (bukan edit binary versi rejected).

#### Cancel approval

`POST /approvals/:id/cancel` menerima JSON dengan `reason` wajib, 1–1000 karakter setelah trim. Actor harus memiliki `approvals.cancel` dan masih berwenang pada dokumen. Dalam departemen yang sama, izin ini berlaku bagi pengaju request atau manager yang berwenang mengelola dokumen itu. System admin memerlukan izin cancel dan scope global. Penugasan sebagai approver saja tidak memberi izin cancel. Seed role contributor untuk cancel pengajuan sendiri, manager untuk departemennya, dan admin untuk scope global.

Lock **document → approval request → version**. Periksa bahwa dokumen masih aktif, request masih `PENDING`, dan target masih current dengan status `PENDING_APPROVAL`. Dalam satu transaksi, ubah request ke `CANCELLED`, isi `decided_by`/ `decided_at`, kembalikan version ke `DRAFT`, naikkan `draft_revision`, dan simpan audit `APPROVAL_CANCELLED` dengan alasan tersanitasi. Pertahankan komentar pengajuan serta pointer current/published. Kembalikan `200` setelah commit. Draft yang sama bisa diajukan lagi melalui request baru dengan snapshot baru, termasuk kepada approver lain. Snapshot pengajuan yang dibatalkan tetap tersimpan pada request itu. Assignment lama berhenti memberi akses ke draft.

### 10.5 Concurrency dan double approval

- Gunakan transaksi + row-level lock untuk serialisasi keputusan. Standarkan urutan lock: **document → approval request (jika ada) → version**; hindari deadlock akibat urutan berbeda.
- Unique partial index `approval_requests(document_id) WHERE status = 'PENDING'` mencegah dua pending request.
- Setelah request diputuskan, approve, reject, atau cancel berikutnya menghasilkan `409 APPROVAL_ALREADY_DECIDED`.
- Hindari audit ganda karena request retry; pada v1, retry keputusan yang sudah selesai tetap `409`. Idempotency key opsional milestone lanjut.
- Seluruh update status request, status version, pointer published, dan audit berada **dalam transaksi yang sama**.
- Soft delete dokumen memakai lock document yang sama sebelum mengecek pending. Jika masih ada approval `PENDING`, kembalikan `409 DOCUMENT_PENDING_APPROVAL`. Jika delete lebih dulu commit, submit/approve/reject/cancel berikutnya tidak dapat memutasi dokumen yang sudah tidak aktif. Simpan `DOCUMENT_DELETED` dalam transaksi delete.

---

## 11. Folder & Metadata Management

### 11.1 Folder rules

- Folder berada di tepat satu departemen.
- Parent dan child harus dalam departemen yang sama.
- Kedalaman folder maksimal 5 level (root = level 1). Membuat subfolder pada level 5 menghasilkan `400 VALIDATION_ERROR`. Pemeriksaan dilakukan di usecase setelah lock parent.
- Pemindahan folder tidak ada di v1.0 (backlog). Folder hanya dibuat, di-rename, dan di-soft-delete, sehingga parent-cycle tidak dapat terbentuk.
- Nama sibling aktif unik dalam folder induk yang sama (termasuk root); gunakan indeks unik yang memperhitungkan `NULL` pada `parent_id`.
- Soft delete hanya untuk folder tanpa child folder dan dokumen yang belum dihapus. Jika masih berisi, kembalikan `409 FOLDER_NOT_EMPTY`.
- Create subfolder dan upload dokumen ke folder mengambil `FOR UPDATE` pada row parent/destination dan memeriksa kembali departemen serta `deleted_at` sebelum insert, di transaksi PostgreSQL yang sama. Delete memakai lock folder yang sama sebelum memeriksa isi dan menulis `deleted_at`. Upload MinIO berlangsung di luar lock. Gunakan PostgreSQL `READ COMMITTED` untuk pemeriksaan isi setelah lock folder. Jika folder sudah terhapus saat transaksi metadata dimulai, tolak insert dan gunakan aturan rollback/cleanup §9.3. Bila perlu lock folder dan dokumen bersama, ambil folder dahulu, lalu urutan document → approval → version.

### 11.2 Metadata

Metadata kustom contoh:

```json
{
  "category": "CONTRACT",
  "metadata": {
    "vendor": "PT Contoh",
    "region": "Jakarta",
    "contract_no": "CTR-001"
  }
}
```

Pilihan v1: kolom `category` adalah field tetap pada `documents`, sementara key-value dinamis masuk `document_metadata`.

**Aturan:** batasi panjang key/value dan jumlah metadata per dokumen, normalisasi key secara konsisten, dan bersihkan karakter kontrol. `documents` dan `document_metadata` menyimpan nilai kerja untuk draft. PATCH field yang ditinjau wajib membawa UUID `version_id` dan integer positif `draft_revision` dari respons draft yang sama. Setelah pengecekan akses, lock document seperti submit. Saat current pending kembalikan `409 DOCUMENT_PENDING_APPROVAL`; saat current sudah `APPROVED` atau `REJECTED` kembalikan `409 INVALID_APPROVAL_STATE`. Untuk current `DRAFT`, cocokkan kedua precondition sebelum menerapkan perubahan. Jika salah satunya stale, kembalikan `409 VERSION_CONFLICT` tanpa mutasi, kenaikan counter, atau audit sukses. Validasi precondition berlaku juga untuk patch yang hasilnya no-op. Untuk setiap PATCH yang efektif, naikkan `documents.draft_revision` dalam transaksi yang sama dengan perubahan dan audit. Counter dimulai dari `1` saat create dan juga bertambah saat upload versi baru atau cancel yang membuka kembali draft. PATCH tanpa perubahan efektif mempertahankan counter. Revisi baru membawa nilai kerja untuk diedit kembali. Folder adalah atribut operasional terpisah. Binary versi dan snapshot tiap pengajuan bersifat immutable.

**Batasan v1.0:** metadata versi yang sudah diputuskan (`APPROVED` atau `REJECTED`) tidak dapat diubah. Perubahan judul, deskripsi, kategori, atau metadata pada dokumen yang sudah diputuskan hanya bisa dilakukan lewat upload versi baru dengan file baru, yang membawa nilai kerja untuk diedit. Revisi metadata tanpa file baru berada di backlog karena `object_key` unik per versi.

---

## 12. Search Design (Tanpa Elasticsearch)

PostgreSQL cukup untuk portfolio v1. Search dibatasi berdasarkan department scope pada **query SQL**, bukan filter setelah semua data dibaca.

Filter:

- `q`: nama dokumen atau kode dokumen.
- `folder_id`, `category`, `owner_id` (sesuai hak akses).
- `latest_status`: status versi proyeksi, yaitu current jika terlihat dan published sebagai fallback.
- `has_published`: apakah punya approved version.
- `metadata_key` + `metadata_value`.
- `page`, `limit` (default 20; max 100).
- `sort`: allowlist misalnya `created_at_desc`, `title_asc`.

Contoh SQL konseptual. Parameter actor seluruhnya berasal dari hasil otorisasi yang dibaca dari PostgreSQL:

```sql
SELECT d.id, d.code, d.created_at,
       CASE WHEN v.status = 'DRAFT' THEN d.title ELSE a.review_snapshot->>'title' END AS title,
       v.id AS latest_version_id, v.version_no AS latest_version_no,
       v.status AS latest_status,
       CASE WHEN v.status = 'DRAFT' AND v.id = d.current_version_id
            THEN d.draft_revision END AS draft_revision,
       (d.published_version_id IS NOT NULL) AS has_published
FROM documents d
JOIN document_versions v ON v.document_id = d.id AND v.id = CASE
    WHEN $9::boolean AND (
        d.owner_id = $10::uuid OR $11::boolean OR $1::boolean OR EXISTS (
            SELECT 1 FROM approval_requests a
            WHERE a.document_id = d.id AND a.version_id = d.current_version_id
              AND a.approver_id = $10::uuid AND a.status <> 'CANCELLED'
        )
    ) THEN d.current_version_id
    ELSE d.published_version_id
END
LEFT JOIN approval_requests a ON a.document_id = d.id AND a.version_id = v.id
    AND a.status = CASE WHEN v.status = 'PENDING_APPROVAL' THEN 'PENDING' ELSE v.status END
WHERE d.deleted_at IS NULL
  AND ($1::boolean OR d.department_id = $2::uuid)
  AND (v.status = 'DRAFT' OR a.id IS NOT NULL)
  AND ($3::text IS NULL OR
       (CASE WHEN v.status = 'DRAFT' THEN d.title ELSE a.review_snapshot->>'title' END)
           ILIKE '%' || $3 || '%' OR d.code ILIKE '%' || $3 || '%')
  AND ($4::text IS NULL OR v.status = $4)
  AND ($5::text IS NULL OR CASE WHEN v.status = 'DRAFT' THEN EXISTS (
        SELECT 1 FROM document_metadata m
        WHERE m.document_id = d.id
          AND m.key = $5 AND m.value ILIKE '%' || $6 || '%'
      ) ELSE (a.review_snapshot->'metadata'->>($5::text)) ILIKE '%' || $6 || '%' END)
ORDER BY d.created_at DESC, d.id DESC
LIMIT $7 OFFSET $8;
```

`$1` adalah hak scope global untuk admin; `$2` departemen actor; `$9` izin `versions.read_unpublished`; `$10` ID actor; `$11` hak manager untuk dokumen departemennya. Route memeriksa `documents.read` sebelum query.

Bentuk relasi terfilter ini sekali untuk query item dan total sebelum pagination. Sertakan `draft_revision` pada proyeksi current yang berstatus `DRAFT`. Detail dan respons create/upload/PATCH draft mengembalikan pasangan `latest_version_id` dan `draft_revision` yang diambil bersama metadata. Hilangkan field revision jika respons memproyeksikan versi lain. Detail dokumen memakai proyeksi yang sama. Jika current tersembunyi dan pointer published kosong, dokumen dikeluarkan dari list/total dan detail mengembalikan `404`. Riwayat dan download versi spesifik berangkat dari scope dokumen aktif, lalu memeriksa izin tiap versi secara independen dari proyeksi detail. Actor dengan assignment historis non-`CANCELLED` dan izin yang masih berlaku dapat mengakses versi lama yang ditugaskan meski detail `404`. Viewer hanya mendapat versi pada pointer published.

Proyeksi draft menggunakan metadata kerja. Proyeksi pending, approved, atau rejected menggunakan snapshot pengajuan yang cocok dengan versi dan statusnya. Filter judul, kategori, dan metadata serta total membaca proyeksi yang sama. `code` dan `folder_id` tetap berasal dari dokumen.

Ukur list, filter, dan total dengan `EXPLAIN (ANALYZE, BUFFERS)` pada dataset yang mewakili jumlah dokumen dan distribusi departemen. Pakai indeks unik `(document_id, version_no)` untuk riwayat per dokumen dalam urutan menurun. Tambahkan `pg_trgm` atau indeks tambahan ketika query plan dan latency menunjukkan kebutuhan. `ILIKE '%...%'` pada ekspresi `CASE` tidak memakai indeks trigram biasa. Jika pengukuran menunjukkan masalah, siapkan kolom pencarian tersimpan atau `tsvector` per versi, dan batasi `page * limit` atau beralih ke keyset pagination.

**Pembagian milestone:** M01 menyediakan `GET /documents` dasar (pagination dan scope departemen, proyeksi current/published) tanpa `q`, filter metadata, dan `sort`. M03 menambahkan parameter filter, sort, indeks, dan pengukuran query plan.

---

## 13. REST API Design

**Base URL:** `/api/v1`  
**Authentication:** `Authorization: Bearer <access_token>`  
**Content-Type:** `application/json` kecuali upload `multipart/form-data`.

### 13.1 Auth & users

| Method | Endpoint | Fungsi | Permission |
|---|---|---|---|
| POST | `/auth/login` | Login. `429 LOGIN_RATE_LIMITED` setelah gagal berulang (§8.1) | Public |
| POST | `/auth/refresh` | Rotate refresh token | Refresh session valid |
| POST | `/auth/logout` | Cabut sesi `sid` dari bearer JWT, tanpa body. `204` setelah selesai | Authenticated/session |
| GET | `/me` | Profil user | Authenticated |
| GET | `/departments` | Daftar departemen | Authenticated |
| GET | `/users` | Daftar user dengan filter departemen biasa | `users.read` |
| GET | `/users?eligible_approvers=true` | Direktori approver terbatas | `approvals.submit` |
| POST | `/users` | Create user | `users.manage` |
| PATCH | `/users/:id` | Update user/status/role | `users.manage` |
| POST | `/users/:id/password-reset` | Admin menetapkan password baru (`{"new_password": "..."}`), `204`. Menaikkan `auth_version` dan mencabut semua sesi | `users.manage` |

Pengelolaan role dibatasi pada penetapan `role_codes` lewat `POST/PATCH /users`. Daftar role dibaca dari seed. `GET /roles` ada di backlog.

Mode direktori `eligible_approvers=true` hanya menyertakan user aktif di departemen actor yang memiliki `approvals.review`, dengan actor sendiri dikecualikan. Dari setiap user kembalikan `id` dan `full_name`. Parameter departemen eksternal ditolak dengan `400` pada mode ini. Hasil berpaginasi dan diurutkan berdasarkan nama lalu ID. Daftar ini memberi kandidat umum per departemen. Submit menerapkan pemeriksaan khusus dokumen dan menolak owner serta pembuat versi target.

### 13.2 Folder

| Method | Endpoint | Fungsi |
|---|---|---|
| GET | `/folders` | List/tree folder dalam scope |
| POST | `/folders` | Create folder |
| GET | `/folders/:id` | Folder detail |
| PATCH | `/folders/:id` | Rename folder |
| DELETE | `/folders/:id` | Soft delete folder kosong. Jika berisi, `409 FOLDER_NOT_EMPTY` |

### 13.3 Document & version

| Method | Endpoint | Fungsi |
|---|---|---|
| POST | `/documents` | Upload document (multipart) |
| GET | `/documents` | List/search/filter/paginate |
| GET | `/documents/:id` | Detail dokumen + current/published info |
| PATCH | `/documents/:id` | Update title, description, category, metadata pada current draft dengan `version_id` dan `draft_revision` |
| DELETE | `/documents/:id` | Soft delete. Jika approval masih pending, `409 DOCUMENT_PENDING_APPROVAL` |
| POST | `/documents/:id/versions` | Upload versi baru (multipart) |
| GET | `/documents/:id/versions` | List version history |
| GET | `/documents/:id/download` | Download published version |
| GET | `/documents/:id/versions/:versionNo/download` | Download versi spesifik dengan authz |

### 13.4 Approval

| Method | Endpoint | Fungsi |
|---|---|---|
| POST | `/documents/:id/submit` | Ajukan current draft yang cocok dengan `version_id` dan `draft_revision` ke approver independen |
| GET | `/approvals/tasks` | List approval assigned ke user beserta `version_id`, `version_no`, dan `review_snapshot` yang diotorisasi |
| GET | `/documents/:id/approvals` | Approval history dokumen |
| POST | `/approvals/:id/approve` | Approve pending request |
| POST | `/approvals/:id/reject` | Reject pending request + reason |
| POST | `/approvals/:id/cancel` | Cancel pending request + reason; butuh `approvals.cancel` dan scope yang sesuai |

### 13.5 Audit & system

| Method | Endpoint | Fungsi |
|---|---|---|
| GET | `/documents/:id/audits` | History dokumen (permission khusus) |
| GET | `/audit-logs` | Audit lintas dokumen, admin only |
| GET | `/health/live` | Process alive |
| GET | `/health/ready` | DB + MinIO dependencies reachable |
| GET | `/swagger/*any` | Swagger UI (atur keamanan pada production) |

Kedua endpoint audit berpaginasi (`page`, `limit` default 20 maksimum 100) dan diurutkan `created_at DESC, id DESC`. `/audit-logs` menerima filter `actor_id`, `action`, `resource_type`, `from`, dan `to` (UTC). Filter memakai indeks `idx_audit_time`, `idx_audit_actor_time`, dan `idx_audit_resource_time`.

### 13.5.1 Pembagian endpoint per milestone

| Milestone | Endpoint |
|---|---|
| M01 | `/auth/*`, `/me`, `/departments`, `GET /users?eligible_approvers=true`, `PATCH /users/:id`, `POST /users/:id/password-reset`, `POST /documents` (tanpa `folder_id`), `GET /documents` (list dasar dengan pagination), `GET /documents/:id`, kedua download, `POST /documents/:id/submit`, `GET /approvals/tasks`, approve, reject, `/health/*` |
| M02 | `POST/GET /users`, `/folders`, `folder_id` pada upload, `PATCH` dan `DELETE /documents/:id`, `POST` dan `GET /documents/:id/versions`, cancel, `GET /documents/:id/approvals`, `GET /documents/:id/audits`, `GET /audit-logs` |
| M03 | Filter dan search pada `GET /documents`, indeks, reconciliation read-only |
| M04 | Swagger UI, Postman penuh, `make demo` |

### 13.6 Request samples

Create document — `multipart/form-data`:

```text
POST /api/v1/documents
Authorization: Bearer <token>
Idempotency-Key: doxera-demo-contract-v1
Content-Type: multipart/form-data

file          = @docs/examples/contract-v1.pdf
 title        = Vendor Contract 2026
 description  = Renewal agreement
 folder_id    = <uuid>        (optional)
 category     = CONTRACT
 metadata     = {"vendor":"PT Contoh","region":"Jakarta"}
```

Submit:

```http
POST /api/v1/documents/1ce.../submit
Authorization: Bearer <token>
Content-Type: application/json

{"version_id":"3fb70443-8a54-4e65-b8b9-2fb4be9d4211","draft_revision":1,"approver_id":"6ab...","message":"Mohon review kontrak."}
```

Reject:

```http
POST /api/v1/approvals/7ef.../reject
Authorization: Bearer <token>
Content-Type: application/json

{"reason":"Nomor kontrak tidak sesuai."}
```

### 13.7 Response contracts

Success:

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
  "request_id": "req-optional"
}
```

Paginated:

```json
{
  "data": [],
  "meta": { "page": 1, "limit": 20, "total": 0, "total_pages": 0 },
  "request_id": "req-optional"
}
```

Error:

```json
{
  "error": {
    "code": "APPROVAL_ALREADY_DECIDED",
    "message": "Approval request has already been processed.",
    "details": null
  },
  "request_id": "req-optional"
}
```

### 13.8 HTTP status mapping

| Status | Penggunaan |
|---|---|
| 200 | Read/update/approval sukses |
| 201 | Resource berhasil dibuat |
| 204 | Soft-delete/logout sukses |
| 400 | Invalid input atau parameter tidak valid |
| 401 | Token tidak ada/kedaluwarsa/invalid |
| 403 | Resource terlihat, tetapi actor tidak boleh melakukan tindakan. Pada route tanpa resource ID, actor tidak memiliki permission route |
| 404 | Resource tidak ditemukan atau tidak terlihat, dengan code, message, dan details yang sama pada kedua keadaan |
| 409 | Konflik state untuk resource yang sudah terlihat dan tindakan yang diizinkan, termasuk `DOCUMENT_NOT_PUBLISHED` pada unduhan default |
| 413 | Upload melebihi batas |
| 415 | Media type tidak diizinkan |
| 429 | `LOGIN_RATE_LIMITED` (throttle login) atau `UPLOAD_CAPACITY_EXCEEDED` (slot upload penuh) |
| 500 | Unexpected server error, detail internal tidak terekspos |
| 503 | Dependency not ready atau unduhan gagal menyimpan audit (`AUDIT_UNAVAILABLE`) |

Untuk route per-resource, lakukan auth dan validasi format input, lalu tentukan visibilitas target sebelum mengembalikan error permission tindakan atau konflik state. Terapkan kembali scope dan state di bawah lock untuk mutasi. Gunakan `DOCUMENT_NOT_FOUND` pada route dokumen/versi dan `NOT_FOUND` pada route per-resource lainnya jika resource tidak ada atau tidak terlihat. Pada approval yang terlihat, actor yang tidak ditugaskan menerima `403 APPROVAL_NOT_ASSIGNED` untuk tindakan keputusan. Jangan cantumkan metadata atau alasan visibilitas pada `404`; `request_id` tetap berbeda per request. Gagal baca awal MinIO setelah otorisasi menghasilkan `503 STORAGE_UNAVAILABLE`. Jika pembacaan awal berhasil tetapi audit gagal atau commit belum terkonfirmasi, gunakan `503 AUDIT_UNAVAILABLE`.

**Error codes stabil:** `VALIDATION_ERROR`, `INVALID_CREDENTIALS`, `FORBIDDEN`, `NOT_FOUND`, `DOCUMENT_NOT_FOUND`, `DOCUMENT_NOT_PUBLISHED`, `DOCUMENT_PENDING_APPROVAL`, `VERSION_CONFLICT`, `APPROVAL_NOT_ASSIGNED`, `APPROVAL_ALREADY_DECIDED`, `INVALID_APPROVAL_STATE`, `FILE_TOO_LARGE`, `UNSUPPORTED_FILE_TYPE`, `STORAGE_UNAVAILABLE`, `AUDIT_UNAVAILABLE`, `FOLDER_NOT_EMPTY`, `UPLOAD_COMMIT_UNKNOWN`, `UPLOAD_IDEMPOTENCY_CONFLICT`, `UPLOAD_CAPACITY_EXCEEDED`, `LOGIN_RATE_LIMITED`.

Validasi memakai `400 VALIDATION_ERROR` secara konsisten, termasuk kedalaman folder, kebijakan password, dan field yang hilang atau tidak valid. Doxera tidak memakai `422`. Pada approval yang tidak terlihat bagi actor, kembalikan `404 NOT_FOUND` yang identik dengan approval yang tidak ada (§8.3).

---

## 14. Code Contracts dan Dependency Injection

Kode di bawah adalah **contoh bentuk interface**, bukan implementasi lengkap/siap compile.

### 14.1 Domain entity (tanpa framework)

```go
package domain

import "time"

type VersionStatus string

const (
    VersionDraft    VersionStatus = "DRAFT"
    VersionPending  VersionStatus = "PENDING_APPROVAL"
    VersionApproved VersionStatus = "APPROVED"
    VersionRejected VersionStatus = "REJECTED"
)

type Document struct {
    ID                 string
    DepartmentID       string
    OwnerID            string
    Title              string
    CurrentVersionID   string
    PublishedVersionID *string
    CreatedAt          time.Time
}
```

### 14.2 Port interfaces

```go
package port

import (
    "context"
    "io"

    "doxera/internal/domain"
)

type DocumentRepository interface {
    GetByID(ctx context.Context, documentID string) (*domain.Document, error)
    // Methods yang perlu transactional row lock harus memakai executor transaction.
}

type ObjectStorage interface {
    Put(ctx context.Context, key string, body io.Reader, size int64, mime string) error
    Get(ctx context.Context, key string) (io.ReadCloser, error)
    Delete(ctx context.Context, key string) error
}

type TxOutcome uint8

const (
    CommitUnknown TxOutcome = iota
    Committed
    RolledBack
)

type TxManager interface {
    WithinTx(ctx context.Context, fn func(ctx context.Context) error) (TxOutcome, error)
}
```

**TxManager implementation detail:** pada implementasi PostgreSQL, `WithinTx` membuat `pgx.Tx`, meneruskannya lewat transaction-scoped repository/executor yang eksplisit. Jangan sembunyikan transaction handle di global variable, dan jangan menganggap `context.Context` sebagai generic data store tanpa kontrak internal yang jelas. Pilih satu mekanisme transaksi dan pakai konsisten. Bedakan hasil `Committed`, `RolledBack` (termasuk commit belum dikirim), dan `CommitUnknown`; hanya `RolledBack` boleh memicu kompensasi MinIO. Jangan klasifikasikan seluruh error `Commit` sebagai rollback.

### 14.3 Usecase

```go
package document

import (
    "context"
    "doxera/internal/usecase/port"
)

type Usecase struct {
    documents port.DocumentRepository
    storage   port.ObjectStorage
    tx        port.TxManager
    // versions, authz, audit, clock, logger omitted for brevity
}

func NewUsecase(
    documents port.DocumentRepository,
    storage port.ObjectStorage,
    tx port.TxManager,
) *Usecase {
    return &Usecase{documents: documents, storage: storage, tx: tx}
}

func (u *Usecase) GetDocument(ctx context.Context, actorID, id string) error {
    // load actor permissions + scoped document, apply business rules
    return nil
}
```

### 14.4 Controller

```go
package http

import (
    "context"
    "net/http"

    "github.com/gin-gonic/gin"
)

type DocumentUsecase interface {
    GetDocument(ctx context.Context, actorID, id string) error
}

type DocumentController struct {
    usecase DocumentUsecase
}

func (h *DocumentController) Get(c *gin.Context) {
    actorID := c.GetString("actor_id") // set by trusted authentication middleware
    err := h.usecase.GetDocument(c.Request.Context(), actorID, c.Param("id"))
    if err != nil {
        writeDomainError(c, err) // centralized error translation
        return
    }
    c.JSON(http.StatusOK, gin.H{"data": "example"})
}
```

Gunakan typed result pada implementasi nyata, bukan dummy `"example"`; kode singkat ini hanya memperlihatkan dependency direction.

### 14.5 Repository

```go
package postgres

// Repository mengimplementasikan port.DocumentRepository.
// SQL ditulis memakai pgxpool/transaction-scoped executor.
// Gunakan parameterized queries, explicit errors, dan context cancellation.
// SELECT ... FOR UPDATE hanya dipakai di dalam transaction scope.
```

### 14.6 Bootstrap dependencies

```text
main.go
  └── LoadConfig
      └── InitLogger
          └── InitPGXPool + Run/CheckMigrations
              └── InitMinIOClient
                  └── NewPostgresRepositories
                      └── NewMinIOStorage
                          └── NewUsecases(repos, storage, tx, logger)
                              └── NewControllers(usecases)
                                  └── RegisterGinRoutes + Middleware
                                      └── HTTPServer.ListenAndServe
```

---

## 15. Error Handling, Audit, dan Observability

### 15.1 Error handling

- Domain/usecase mengembalikan **typed/sentinel errors**, misalnya `ErrDocumentNotFound`, `ErrVersionConflict`, `ErrForbidden`.
- Controller/central error mapper mengubahnya ke HTTP status dan stable error code.
- SQL errors tidak dipaparkan ke API.
- Kenali unique violation PostgreSQL (`23505`) dan ubah menjadi `409` sesuai konteks.
- Propagasikan `context.Context`; beri timeout ke database calls/object operations yang sesuai.

### 15.2 Audit design

Event minimal:

| Action | Trigger |
|---|---|
| `AUTH_LOGIN_SUCCESS` / `AUTH_LOGIN_FAILED` | Login (failed boleh ditulis sebagai security event tanpa actor) |
| `DOCUMENT_CREATED` | Document + v1 dibuat |
| `DOCUMENT_METADATA_UPDATED` | Metadata/title berubah |
| `DOCUMENT_VERSION_CREATED` | Revisi baru |
| `DOCUMENT_DOWNLOAD_STARTED` | Download authorized dan pembacaan awal berhasil. Audit wajib commit sebelum respons file dikirim |
| `DOCUMENT_DELETED` | Soft delete |
| `APPROVAL_SUBMITTED` | Dokumen diajukan |
| `APPROVAL_APPROVED` | Approver menyetujui |
| `APPROVAL_REJECTED` | Approver menolak |
| `APPROVAL_CANCELLED` | Pengaju atau pengelola yang berizin membatalkan; draft dibuka kembali |
| `FOLDER_CREATED` / `FOLDER_UPDATED` / `FOLDER_DELETED` | Folder action |
| `USER_ROLE_CHANGED` | Perubahan role atau departemen user |
| `USER_STATUS_CHANGED` | User dinonaktifkan atau diaktifkan kembali |
| `USER_PASSWORD_RESET` | Admin mereset password. Detail tidak memuat password |

Untuk mutasi PostgreSQL, **audit insert harus berada dalam transaksi yang sama** dengan mutasi domain agar tidak terjadi state berubah tanpa audit. Pada M01, terapkan sejak create dokumen (upload awal), submit, approve, reject, serta perubahan status, role, dan password user. Pada upload awal, metadata, versi v1, pointer, receipt, dan audit merupakan satu commit. Jika insert audit gagal, seluruh transaksi rollback dan cleanup object mengikuti §9.3. M02 memperluas audit ke mutasi folder, update metadata, soft delete, revisi, dan cancel. Untuk unduhan, commit audit `DOCUMENT_DOWNLOAD_STARTED` sesudah pembacaan awal dan sebelum menulis respons file sesuai §9.5. Catat kegagalan transfer akhir sebagai kejadian operasional tersendiri. Evaluasi requirement compliance sebelum menyebut audit tamper-proof.

Fields audit: actor, aksi, target, timestamp, request_id, source IP (hanya dari trusted proxy/header handling), user agent, detail tersanitasi. Jangan simpan plaintext token, password, atau isi dokumen di `details`.

**Append-only:** application DB account tidak boleh `UPDATE`/`DELETE` audit_logs. Backup/retention untuk audit didefinisikan melalui operational policy.

**Batasan pertumbuhan (v1.0):** `audit_logs` dan `upload_receipts` hanya bertambah. Receipt tidak boleh dipurge pada v1.0 karena jaminan idempotensi, dan audit tidak punya retention otomatis karena akun API tidak boleh `DELETE`. Operator perlu memantau ukuran kedua tabel dan menjadwalkan backup serta partisi manual bila perlu. Kebijakan retention dan purge dibahas di M07 ([backlog](docs/post-mvp.md)).

### 15.3 Structured logging

Standar log JSON:

```json
{
  "time": "2026-11-23T04:00:00Z",
  "level": "INFO",
  "request_id": "req_01...",
  "module": "approval",
  "event": "approval.approved",
  "document_id": "<uuid>",
  "approval_id": "<uuid>",
  "actor_id": "<uuid>",
  "duration_ms": 28
}
```

Log request start/end, action start/end, dependency failure, SQL conflict, MinIO upload/cleanup, dan panic recovery. Jangan log binary, bearer token, password, atau metadata sensitif yang tidak diperlukan.

### 15.4 Health and graceful shutdown

- M01: `/health/live` memberi `200` saat proses HTTP bisa merespons, tanpa probe dependency.
- M01: `/health/ready` menjalankan ping PostgreSQL dan probe baca ringan yang terautentikasi pada bucket privat dengan service account API. Pakai timeout pendek pada kedua probe. Kembalikan `200` hanya jika keduanya berhasil dan `503` setelah timeout, akses ditolak, atau dependency gagal. Probe tidak menulis object, tidak memerlukan akun demo dari seed, dan tidak mengeluarkan detail kredensial atau error internal.
- M03 memperluas tes outage dan graceful shutdown: hentikan penerimaan request baru, turunkan readiness saat draining, tunggu request in-flight dengan batas waktu, lalu tutup HTTP server dan DB pool.
- Gunakan timeout terpisah untuk HTTP read headers, request, DB, dan storage; hindari request menggantung tanpa batas.

---

## 16. Security Threats dan Mitigations

| Risiko | Mitigasi |
|---|---|
| Broken object-level authorization (IDOR/BOLA) | Scoped query + per-resource authorization pada semua detail/download/mutation |
| File overwrite | Immutable UUID key, unik version number, no overwrite operation |
| Malicious upload | Size limit, MIME/signature validation, private bucket, antivirus di hardening phase |
| Cross-department data leak | Scope dari authenticated actor, bukan `department_id` request |
| Self-approval | Approver berbeda dari pengaju, owner dokumen, dan pembuat versi; actor harus assigned approver |
| Approval race | PostgreSQL transaction + row lock + partial unique index |
| Password/refresh token leak | Argon2id, hashed refresh token, no secret logs, rotation |
| SQL injection | Parameterized queries; sort columns allowlist |
| Filename/path traversal | Random object key, sanitized download filename |
| Data disclosure in error | Consistent domain error, no SQL/MinIO internals in HTTP |
| Cross-origin abuse | CORS allowlist; avoid wildcard dengan credentials |
| Excessive request load | Body limit, timeouts, rate limit auth/upload (hardening) |

**Deployment security:** `.env` tidak di-commit, `.env.example` tanpa secret asli; bucket nonpublic; user service MinIO least privilege; credential rotation documented; TLS/reverse proxy untuk environment terakses jaringan.

---

## 17. Deployment & Configuration

### 17.1 Local Docker Compose

```mermaid
flowchart LR
    Dev[Developer / API Client] --> API[doxera-api :8080]
    API --> PG[(postgres :5432)]
    API --> MINIO[(minio :9000)]
    MINIO --- UI[MinIO Console :9001 / dev only]
```

**Jalur Compose M01:**

1. `postgres` dan `minio` memiliki healthcheck. Setelah PostgreSQL sehat, job `init-db-role` menyiapkan login runtime `doxera_api` dengan `POSTGRES_APP_PASSWORD`. `POSTGRES_USER` dan `POSTGRES_PASSWORD` dipakai untuk bootstrap dan migrasi. API hanya menerima kredensial runtime. Di luar Compose, konfigurasi URL API lewat `DATABASE_URL` dan URL migrator lewat `MIGRATION_DATABASE_URL`.
2. Setelah `init-db-role` sukses, service `migrate` menjalankan SQL versioned dan keluar `0` jika sukses atau tidak ada perubahan. Migrasi memiliki objek skema dan memberikan grant eksplisit ke `doxera_api`. Pada bootstrap, runtime bisa membaca `departments`. Saat `audit_logs` dibuat, beri `INSERT` dan `SELECT` tanpa grant mutasi lain atau ownership. Error job keluar nonnol dengan log teredaksi.
3. Setelah MinIO sehat, service `init-bucket` memakai kredensial root untuk memastikan bucket privat dan service account API dengan akses terbatas pada bucket itu. Probe/API memakai service account. Init aman dijalankan ulang. Kredensial root tidak diteruskan ke API.
4. `api` menunggu `migrate` dan `init-bucket` dengan `condition: service_completed_successfully`. Kegagalan `init-db-role` juga menahan API lewat dependensi migrasi. Periksa `docker compose ps -a` dan `docker compose logs init-db-role migrate init-bucket`. Uji dari volume kosong, upgrade dari migrasi 000001, startup ulang, dan kegagalan masing-masing job pada project Compose terisolasi.

### 17.2 Environment variables

```dotenv
APP_ENV=development
HTTP_HOST=0.0.0.0
HTTP_PORT=8080
HTTP_READ_TIMEOUT=60s
HTTP_WRITE_TIMEOUT=300s
POSTGRES_DB=doxera
POSTGRES_USER=doxera
POSTGRES_PASSWORD=replace-with-local-db-password
POSTGRES_APP_PASSWORD=replace-with-local-db-api-password
# Outside Compose, use DATABASE_URL for API and MIGRATION_DATABASE_URL for migrations.
DB_MAX_CONNS=20
JWT_ACCESS_SECRET=replace-with-long-random-secret
JWT_ACCESS_TTL=15m
JWT_REFRESH_TTL=168h
LOGIN_MAX_ATTEMPTS=5
LOGIN_WINDOW=15m
# Seed (make seed). Kosong berarti seed menolak berjalan.
SEED_ADMIN_PASSWORD=
SEED_DEMO_PASSWORD=
MINIO_ENDPOINT=minio:9000
MINIO_ROOT_USER=doxera-root-local
MINIO_ROOT_PASSWORD=replace-with-local-minio-root-password
MINIO_ACCESS_KEY=doxera-local
MINIO_SECRET_KEY=replace-with-local-minio-service-password
MINIO_BUCKET=doxera-documents
MINIO_USE_SSL=false
MAX_UPLOAD_BYTES=26214400
MAX_UPLOAD_REQUEST_BYTES=27262976
MAX_CONCURRENT_UPLOADS=4
LOG_LEVEL=info
```

`HTTP_READ_TIMEOUT` dan `HTTP_WRITE_TIMEOUT` berlaku global untuk semua route, tanpa timeout per route. Batas tulis 300 detik membatasi lama satu unduhan streaming dan harus disesuaikan jika file atau jaringan lebih lambat. Throttle login (`LOGIN_MAX_ATTEMPTS`, `LOGIN_WINDOW`) dihitung per instance di memori.

Contoh hanya untuk local development. Production harus memakai secret manager atau deployment secret yang sesuai, TLS, backup, dan opsi enkripsi storage.

### 17.3 Makefile commands

```text
make dev               # docker compose up --build
make down              # docker compose down
make migrate-up        # apply migrations
make migrate-down      # rollback one migration in development only
make seed              # buat admin dan akun demo. Wajib SEED_ADMIN_PASSWORD/SEED_DEMO_PASSWORD; role dan permission berasal dari migrasi
make test              # go test ./...
make test-integration  # run integration tests against disposable services
make lint              # golangci-lint run
make swagger           # regenerate Swagger docs from annotations
make build             # compile binary
make check             # lint + test + build + API artifact check
```

**Note:** `migrate-down` tidak boleh otomatis dilakukan di production. Setiap perubahan schema harus melalui migration bernomor.

### 17.4 CI pipeline

Trigger PR/push ke `main`:

1. `gofmt` + `go vet` + lint.
2. Unit tests + race detector bila feasible.
3. Start PostgreSQL + MinIO disposable; migration + integration tests.
4. Build binary / Docker image.
5. Cek Swagger artifacts dan Postman collection sinkron dengan endpoint terdaftar.
6. Secret scan + dependency scan (opsional recommended).

---

## 18. Testing Strategy

### 18.1 Unit tests (utama pada usecase)

Dependency database dan MinIO diganti dengan fake/mock interface.

| Test case | Expected |
|---|---|
| Contributor upload di departemen sendiri | Success |
| User upload ke folder departemen lain | Forbidden |
| Viewer membaca unpublished draft tanpa versi terlihat | `404 DOCUMENT_NOT_FOUND` |
| Viewer boleh melihat dokumen tetapi mencoba aksi yang dilarang | `403 FORBIDDEN` |
| Owner berizin download meminta unduhan default sebelum approval pertama | `409 DOCUMENT_NOT_PUBLISHED` |
| Upload versi ketika pending approval | Conflict |
| Submit approval ke diri sendiri | Rejected |
| Submit ke user departemen lain | Rejected |
| Submit versi selain draft | Conflict |
| Approve oleh non-assigned approver | Forbidden |
| Reject tanpa alasan | Validation error |
| Approve setelah reject/approve/cancel | Conflict; no duplicate audit |
| Approver nonaktif saat pending, lalu cancel oleh pengaju/manager | Version kembali DRAFT, pointer published tetap, bisa submit ke approver lain |
| Logout lebih dulu atau setelah refresh menyimpan hash baru | Kedua urutan mencabut sesi yang sama dan token refresh tidak berlaku sesudah logout |
| Upload object gagal | Tidak ada row DB yang dibuat |
| File tepat batas, file di atas batas, atau multipart melampaui batas | Tepat batas diterima jika body masih muat. Di atas batas memberi `413` tanpa PutObject |
| Slot upload habis atau client membatalkan | Slot penuh memberi `429`; staging dibersihkan dan slot tersedia lagi setelah pembatalan |
| MinIO gagal pada baca pertama | Tidak ada header file sukses atau audit `DOCUMENT_DOWNLOAD_STARTED` |
| Rollback terkonfirmasi setelah MinIO success | Cleanup hanya untuk object baru |
| DB commit sukses tetapi respons hilang | Object tetap ada; verifikasi referensi pada primary atau laporkan hasil belum pasti |
| PATCH metadata oleh dua editor dari pasangan versi/revision yang sama | PATCH pertama berhasil. PATCH kedua mendapat `409 VERSION_CONFLICT` tanpa menimpa metadata atau mencatat audit sukses |
| Audit gagal setelah pembacaan awal MinIO | `503 AUDIT_UNAVAILABLE`, stream ditutup dan tidak ada byte file yang terkirim |
| Submit dengan version ID lama atau revision lama pada versi yang sama | `409 VERSION_CONFLICT`, tanpa perubahan state/audit |
| Editor mengajukan ke owner atau pembuat versi | Penugasan ditolak. Uji ulang predikat yang sama pada approve/reject |
| Delete bersamaan dengan insert isi folder | Lock menserialisasi operasi; folder terhapus tidak memiliki isi baru |
| Revisi v2 ditolak | Published tetap v1 |
| Logout lalu pakai access token lama dari sesi itu | `401` pada request berikutnya, sesi login lain tetap valid |
| Login gagal berulang untuk kombinasi IP dan email yang sama | `429 LOGIN_RATE_LIMITED` setelah `LOGIN_MAX_ATTEMPTS`. Kombinasi lain tidak terpengaruh dan login sukses mereset hitungan |
| Admin reset password user | `204`. Semua sesi dan JWT lama user ditolak, login memakai password baru, dan audit `USER_PASSWORD_RESET` tidak memuat password |
| Seed tanpa `SEED_*` atau di luar `development` | Seed keluar nonnol dan tidak membuat akun. Di luar development tidak ada akun demo |
| Upload revisi saat current `DRAFT` | Versi baru jadi current, `draft_revision` naik, draft lama tetap `DRAFT` di riwayat dan submit-nya ditolak `409 VERSION_CONFLICT` |
| Approval diakses pihak tak berhak (approver lama yang dibatalkan, viewer) | `404 NOT_FOUND`. Pengaju atau manager yang mencoba approve mendapat `403 APPROVAL_NOT_ASSIGNED` |
| Dokumen baru dibuat dengan FK pointer ditunda | Insert dokumen, versi, dan pointer berhasil dalam satu transaksi. Pointer tidak valid membuat COMMIT gagal |
| User tanpa `documents.download` mengunduh versi yang terlihat | `403 FORBIDDEN`, tanpa audit `STARTED` |
| Subfolder pada kedalaman 5 | `400 VALIDATION_ERROR` |

### 18.2 Integration tests

- Repository with PostgreSQL: FK, unique version number, partial unique pending request, pagination, department-scope query.
- MinIO adapter: put/get/delete, non-public bucket, integrity check.
- Migration up/down on disposable DB.
- HTTP Gin endpoints via `httptest`: auth middleware, form upload, validation, response codes.
- Race/concurrency: dua approval decision bersamaan → satu sukses, satu `409`; dua version upload → unique version_no atau clean conflict.

### 18.3 Recommended test priorities

1. Approval transitions dan department authorization.
2. Versioning dan current/published pointer.
3. Upload compensation/error handling.
4. Repository search/scope/constraints.
5. Auth refresh rotation.
6. HTTP happy path dan invalid input.

**Coverage:** target coverage fungsional pada usecase kritis; jangan menjadikan persentase global sebagai satu-satunya quality gate.

---

## 19. Roadmap & Definition of Done

Roadmap memakai pendekatan **jalur tipis dulu**: M01 membuktikan alur inti (login → upload → submit → approve → unduh berizin dengan audit) secara end-to-end, lalu M02 sampai M04 memperluas. Pembagian endpoint per milestone ada di §13.5.1.

### Milestone 01 — Jalur tipis: auth, upload, approval, unduhan, audit

**Deliverables:**

- Project setup, config, DI, structured logging, Docker Compose.
- Akun PostgreSQL runtime terpisah, migrasi skema inti, seed role/permission (migrasi), dan `cmd/seed` untuk admin serta akun demo (dua approver per departemen demo).
- Auth JWT, refresh/logout dengan pengecekan `sid`, throttle login, `PATCH /users/:id` (status/role) dan `POST /users/:id/password-reset` dengan pencabutan token, serta direktori approver.
- Upload dokumen v1 tanpa folder (`folder_id` kosong) via MinIO dengan receipt idempotensi, kode dokumen, kompensasi hanya setelah rollback terkonfirmasi, dan penanganan commit tidak pasti.
- List dasar (pagination, scope departemen) dan detail dokumen dengan proyeksi current/published.
- Submit dengan snapshot, `GET /approvals/tasks`, approve, dan reject.
- Unduhan published dan versi tertentu dengan commit audit sebelum byte file.
- Audit transaksional untuk create dokumen, submit, approve, reject, dan mutasi user. Health probe `/health/live` dan `/health/ready` sebelum seed.
- Panduan `README` dan quickstart yang bisa dijalankan.

**Done when:** setup dari README berhasil dari volume kosong; skenario login → upload → submit → approve → unduh berjalan; dokumen lintas departemen tersembunyi dengan `404`; insert audit yang gagal me-rollback metadata serta receipt upload; logout dan reset password langsung menolak token lama; integration test database/storage berjalan.

### Milestone 02 — Revisi, folder, metadata, dan konkurensi

**Deliverables:**

- Upload revisi immutable (termasuk saat current masih `DRAFT`), riwayat versi, dan retry idempoten untuk revisi.
- Folder CRUD dengan lock, kedalaman maksimal 5, dan `folder_id` pada upload.
- `PATCH` metadata dengan `version_id` dan `draft_revision`, soft delete dokumen, `POST/GET /users`.
- Cancel approval, `GET /documents/:id/approvals`, visibilitas approval, serta audit dokumen dan audit global.
- Perluasan audit transaksional ke folder, metadata, delete, revisi, dan cancel.
- Concurrency tests dan error mapping.

**Done when:** approved v1 tetap downloadable selama v2 draft/rejected; double approval dan cancel-versus-keputusan menghasilkan satu commit; submit stale dan delete saat pending ditolak; audit setiap mutasi konsisten.

### Milestone 03 — Search & Reliability

**Deliverables:**

- PostgreSQL metadata search, filtering, indexes, pagination. List dasar dengan pagination sudah ada sejak M01. M03 menambahkan `q`, filter, sort, dan indeks, serta mengukur query plan.
- Laporan reconciliation read-only untuk orphan atau referensi object yang hilang, beserta tes diagnosis. Kompensasi upload sudah tersedia sejak M01.
- Request ID, tes outage terhadap readiness M01, graceful shutdown, dan pengujian timeout.
- Performance smoke test untuk list, search, dan total dengan dataset representatif dan pemeriksaan query plan.

**Done when:** search dan total hanya memakai versi yang terlihat, termasuk saat current draft berubah. Laporan reconciliation mendeteksi kandidat orphan tanpa menghapus object atau mengganggu upload aktif.

### Milestone 04 — Portfolio Polish & Production-minded Documentation

**Deliverables:**

- Swagger annotations seluruh endpoint + Postman collection konsisten.
- CI lint/test/build/integration.
- `.env.example` sinkron dengan loader konfigurasi, security notes, deployment guide, architecture diagram.
- API examples, seed demo users, demo scenario, dan `make demo` yang menjalankan skenario §24 secara otomatis.
- `CHANGELOG.md`, sample PR workflow, release `v1.0.0`.

**Done when:** reviewer bisa clone, run, login dengan akun demo lokal, jalankan upload → submit → approve → versioning, dan membaca alasan desain/tradeoff.

### Backlog (setelah v1)

- **M05:** Email notification asynchronous + outbox/worker (hindari lost event).
- **M06:** OCR (Tesseract) + indexing hasil ekstraksi; Postgres FTS lebih dulu.
- **M07:** Retention policy/archive & purge jobs dengan legal-hold safeguards, termasuk retention `audit_logs` dan `upload_receipts`.
- **M08:** Digital signature melalui provider nyata dan verifikasi status callback; tidak mengklaim signature legal tanpa integrasi yang benar.
- **Fitur dikeluarkan dari v1.0** (lihat [backlog](docs/post-mvp.md)): arsip/unarchive dokumen, `GET /roles`, pemindahan folder, `POST /me/password`, dan revisi metadata tanpa file baru.

---

## 20. User & Contributor Documentation Plan

Dokumentasi berikut disiapkan secara bertahap dan harus tetap sinkron dengan implementasi.

| File | Target pembaca | Isi |
|---|---|---|
| `README.md` | Semua | Overview, cakupan, batasan, tautan |
| `SYSTEM_DESIGN.md` (root) | Backend contributor | Arsitektur, data model, rules, tradeoffs |
| `docs/reference/api.md` | API consumer | Auth, endpoint, contoh, respons |
| `docs/reference/errors.md` | API consumer | Status HTTP dan error code |
| `docs/reference/database.md` | Backend contributor | Invarian skema, locking, konsistensi storage |
| `docs/reference/configuration.md` | Operator | Variabel lingkungan |
| `docs/guides/*.md` | User | Autentikasi, upload dan versi, approval, folder dan metadata, pencarian |
| `docs/getting-started/*.md` | User | Instalasi dan panduan cepat |
| `docs/operations/*.md` | Operator | Deployment, pemantauan, keamanan, pemecahan masalah |
| `docs/ai/*.md` | Contributor | Paket kerja, matriks verifikasi, catatan keputusan (ADR), worklog |
| `docs/postman/Doxera.postman_collection.json` | API consumer | Semua request tersusun per module |
| `docs/postman/Doxera.local.postman_environment.json` | API consumer | Base URL dan contoh variabel non-secret |
| `CHANGELOG.md` | Semua | Perubahan antar release |
| `CONTRIBUTING.md` | Contributor | Cara kontribusi dan standar kerja |
| `.env.example` | Operator | Template konfigurasi lokal |

**Aturan wajib per endpoint baru/diubah:**

1. Implementasikan controller, usecase, repository/port seperlunya.
2. Tambahkan request validation, permission policy, dan error mapping.
3. Tambahkan unit/integration test untuk happy/negative path.
4. Update Swagger annotations + generate artifacts.
5. **Update Postman Collection** di folder modul terkait, termasuk contoh sukses/error.
6. Update `docs/reference/api.md` dan panduan di `docs/guides` jika perilaku user berubah.
7. Pastikan PR/CI lulus.

**Swagger adalah kontrak dokumentasi utama**; Postman merupakan koleksi praktis untuk pengujian manual. Jangan biarkan keduanya berbeda.

---

## 21. Vibe Coding / AI-Assisted Development Guardrails

Agar pengembangan berbantuan AI tetap terkendali:

1. **Satu milestone → satu module/task kecil → satu PR.** Jangan generate seluruh aplikasi sekaligus.
2. Awali task dengan: target fitur, input/output, business rules, error codes, tabel terkait, dan acceptance test.
3. Ikuti arah ketergantungan `controller → usecase → repository/port`. Tidak ada SQL/MinIO di controller.
4. Tidak boleh menghilangkan department scope demi membuat test lolos.
5. Setiap mutation harus membahas apakah perlu transaction dan audit.
6. Object MinIO immutable. Jangan overwrite version lama.
7. Gunakan parameterized SQL, context propagation, clean errors, dan struktur yang konsisten.
8. Tambahkan migration (up/down bila aman) dan integration test setiap mengubah schema.
9. Pastikan `current_version_id` dan `published_version_id` benar di semua transition.
10. Jangan menambah Redis, RabbitMQ, microservice, atau library besar tanpa kebutuhan dan keputusan desain tertulis.
11. Setiap endpoint baru: test + Swagger + Postman + dokumentasi pengguna bila relevan.
12. Jangan commit secrets, file dokumen nyata/sensitif, temporary file, atau credentials.
13. Sebelum merge: `make check` + jalankan minimal satu flow end-to-end.

### 21.1 Recommended task prompt template

```text
Feature: <name>
Milestone: M0X
Goal: <one behavior>
Routes: <method + path>
Business rules: <state + role + department rules>
Schema changes: <tables/indexes/migration>
Layers: Controller -> Usecase -> Repository/Storage Port
Success response: <status + payload>
Error responses: <codes>
Tests: <unit, integration, concurrency cases>
Docs to update: Swagger, Postman, docs/reference/api.md, docs/guides/*
Constraints: no unexpected dependencies; no cross-department access; no breaking changes
```

---

## 22. Architecture Decision Records (ADR)

Untuk transparansi portfolio, keputusan penting dicatat di [`docs/ai/decisions.md`](docs/ai/decisions.md). Folder `docs/adr/` terpisah baru dibuat jika catatan itu terlalu panjang.

| ADR | Keputusan | Alasan | Tradeoff |
|---|---|---|---|
| ADR-001 | Modular Monolith | Fokus business logic, simple deployment | Belum independently scalable |
| ADR-002 | PostgreSQL + pgx | Transaksi & row locking eksplisit | Lebih banyak SQL manual |
| ADR-003 | MinIO private bucket | Binary di luar database; S3-compatible | Perlu handling partial failure. Repositori upstream MinIO tidak lagi dipelihara dan edisi komunitas hanya berupa source. Server dibangun dari source pada tag yang dipin dan risikonya (tanpa patch resmi, build lambat) diterima untuk v1.0. Akses lewat port `ObjectStorage` dan SDK S3 agar backend S3-compatible lain dapat menggantikannya |
| ADR-004 | Single-step approval v1 | Business flow nyata tanpa workflow engine | Belum multi-stage |
| ADR-005 | PostgreSQL search | Cukup untuk metadata search | Belum full-text OCR/file content |
| ADR-006 | API streaming download | Authorization dan audit di backend | API menangani traffic download |
| ADR-007 | Lookup actor dan sesi dari PostgreSQL pada setiap request yang dilindungi | Perubahan role, departemen, status akun, dan logout berlaku seketika tanpa daftar revokasi terpisah | JWT tidak lagi stateless penuh. Ada satu query tambahan per request dan DB menjadi dependensi autentikasi (`503` bila gagal, tanpa fallback ke claim). Bisa dikurangi dengan cache singkat di masa depan, dengan konsekuensi jendela keusangan |

---

## 23. Operational Notes

### 23.1 Backup & restore

- Backup PostgreSQL dan MinIO **keduanya**. Satu tanpa yang lain tidak cukup untuk restore fungsional.
- Definisikan urutan/point-in-time konsisten, lakukan uji restore di staging/local.
- Monitor orphan object dan dangling object references.
- Jangan menganggap soft delete sebagai hard delete; kebijakan purge perlu definisi tersendiri.

### 23.2 Observability yang cukup untuk middle backend

Metrik dasar yang dapat dihitung dari log/DB atau diinstrumentasi kemudian:

- Request count/latency/errors per route.
- Upload success/failure + bytes uploaded.
- Approval pending/approved/rejected.
- MinIO failures/cleanup failures.
- DB query latency dan connection pool utilization.

Prometheus/Grafana opsional bila M04 sudah solid; tidak wajib dipasang sejak awal.

### 23.3 Design limitations yang harus dinyatakan di README

- Single organization, no cross-department share.
- Approval hanya satu tahap/satu approver.
- Tidak ada antivirus/OCR/digital signature di v1.
- Download file melalui API (belum presigned URL direct download).
- Object orphan mungkin terjadi pada crash window; diperlukan reconciliation.
- Audit application-level, bukan cryptographically tamper-proof.
- `audit_logs` dan `upload_receipts` hanya bertambah. Retention dan purge ada di backlog M07.
- Throttle login, slot upload, dan staging dihitung per instance, bukan antar instance.
- Metadata versi yang sudah diputuskan hanya berubah lewat upload file baru.
- Tidak ada notifikasi. Approver membaca `GET /approvals/tasks`.
- Arsip dokumen, pemindahan folder, daftar role, dan ganti password mandiri belum tersedia.
- MinIO upstream tidak lagi dipelihara (lihat ADR-003).

---

## 24. End-to-End Demo Scenario

Gunakan seed lokal:

Password diambil dari `SEED_ADMIN_PASSWORD` (admin) dan `SEED_DEMO_PASSWORD` (akun demo). Seed menolak berjalan tanpa nilai tersebut.

- `admin@doxera.local` — SYSTEM_ADMIN.
- `staff.legal@doxera.local` — CONTRIBUTOR (Legal).
- `manager.legal@doxera.local` — APPROVER (Legal).
- `approver.legal@doxera.local` — APPROVER (Legal), approver kedua agar aturan review independen tidak membuntukan alur.
- `staff.finance@doxera.local` — CONTRIBUTOR (Finance).
- `manager.finance@doxera.local` — APPROVER (Finance).
- `approver.finance@doxera.local` — APPROVER (Finance).

Setiap departemen demo memiliki minimal dua approver. Jika satu approver adalah owner atau pembuat versi dokumen, approver lain tetap dapat meninjau.

**Skenario utama:**

1. Login sebagai Legal Contributor.
2. Buat folder `Contracts` (M02 dan seterusnya; di M01 lewati langkah ini dan upload tanpa folder).
3. Upload `docs/examples/contract-v1.pdf`; verifikasi metadata dan version #1 `DRAFT`.
4. Login sebagai Finance Contributor, coba membaca dokumen Legal → ditolak.
5. Kembali ke Legal, submit document ke Legal Approver.
6. Login sebagai Legal Approver, approve → version #1 published.
7. Download published v1.
8. Legal Contributor upload v2, version #2 menjadi Draft dan published masih v1.
9. Submit v2 lalu reject dengan alasan → published tetap v1.
10. Upload v3, approve → published menjadi v3.
11. Periksa version history, approval history, audit trail, dan metadata search (M02 dan M03).
12. Jalankan test concurrency approval dan tunjukkan satu request menang, sisanya conflict (M02).

**Ini adalah demo yang bagus untuk interview:** menampilkan RBAC, scope access, file handling, state machine, transaksi, dan consistency dalam satu alur yang mudah dipahami.

---

## 25. Definition of Done untuk v1.0 Release

- [ ] Semua API v1 terimplementasi dengan response dan error code konsisten.
- [ ] Controller tidak mengakses database ataupun MinIO secara langsung.
- [ ] Business rules ada di usecase; repository fokus data access.
- [ ] Tidak ada cross-department leak pada list/detail/download.
- [ ] File version immutable; current/published pointer benar.
- [ ] Double approval dan concurrent version race terlindungi.
- [ ] DB write dan audit mutasi berada dalam transaction yang sama.
- [ ] Compensation dan orphan recovery didokumentasikan.
- [ ] PostgreSQL migrations + seeder berjalan dari nol.
- [ ] Unit test business rules penting dan integration test berjalan di CI.
- [ ] Swagger dan Postman Collection sinkron dengan seluruh endpoint.
- [ ] Docker Compose + `.env.example` + README quickstart dapat direproduksi.
- [ ] Logout, nonaktif, dan reset password langsung menolak token lama. Throttle login aktif.
- [ ] Seed tidak berisi password default dan menolak berjalan tanpa `SEED_*`.
- [ ] Bukti pengujian (konkurensi, query plan) disimpan di worklog atau `docs/ai`.
- [ ] Security assumptions, non-goals, dan tradeoffs ditulis jelas.
- [ ] Demo user journey end-to-end dapat dijalankan oleh reviewer.

---

## 26. Suggested GitHub Repository Description

**Repository:** `doxera`  
**Title:** `Doxera — Enterprise Document Management & Approval Platform`

> A self-hosted document management backend built with Go, Gin, PostgreSQL, and MinIO. Features immutable file versioning, department-scoped RBAC, document approvals, metadata search, and auditable workflows using clean architecture.

**Suggested topics:** `golang`, `gin`, `postgresql`, `minio`, `clean-architecture`, `document-management`, `approval-workflow`, `rbac`, `backend-portfolio`, `open-source`.
