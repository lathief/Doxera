-- Doxera v1.0: rancangan migrasi 000001 (sumber tunggal skema).
-- Dijalankan oleh akun pemilik skema (migrator). Role doxera_api dibuat
-- oleh job migrate sebelum file ini, dengan password dari environment.
-- Diuji oleh db/design-checks.sql (lihat db/README.md).

REVOKE CREATE ON SCHEMA public FROM PUBLIC;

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

-- Satu baris per login. Refresh mengganti token_hash dan menyimpan hash lama
-- di prev_token_hash agar pemakaian ulang token lama terdeteksi.
CREATE TABLE refresh_sessions (
    id              uuid PRIMARY KEY,
    user_id         uuid NOT NULL REFERENCES users(id),
    token_hash      char(64) NOT NULL UNIQUE,
    prev_token_hash char(64),
    rotated_at      timestamptz,
    expires_at      timestamptz NOT NULL,
    revoked_at      timestamptz,
    created_at      timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX idx_refresh_sessions_user ON refresh_sessions(user_id);
CREATE INDEX idx_refresh_sessions_prev ON refresh_sessions(prev_token_hash)
    WHERE prev_token_hash IS NOT NULL;
CREATE INDEX idx_refresh_sessions_expiry ON refresh_sessions(expires_at);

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
    FOREIGN KEY (department_id, parent_id) REFERENCES folders(department_id, id),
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
    department_id        uuid NOT NULL REFERENCES departments(id),
    folder_id            uuid,
    owner_id             uuid NOT NULL REFERENCES users(id),
    current_version_id   uuid NOT NULL,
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
    title             varchar(255) NOT NULL,
    description       text,
    category          varchar(64) NOT NULL DEFAULT 'GENERAL',
    metadata          jsonb NOT NULL DEFAULT '{}'::jsonb
                      CHECK (jsonb_typeof(metadata) = 'object'),
    draft_revision    bigint NOT NULL DEFAULT 1 CHECK (draft_revision > 0),
    status            varchar(24) NOT NULL DEFAULT 'DRAFT'
                      CHECK (status IN ('DRAFT','PENDING_APPROVAL','APPROVED','REJECTED','SUPERSEDED')),
    created_by        uuid NOT NULL REFERENCES users(id),
    created_at        timestamptz NOT NULL DEFAULT now(),
    UNIQUE (document_id, version_no),
    UNIQUE (document_id, id)
);
-- Maksimal satu versi terbuka (draft atau sedang ditinjau) per dokumen.
CREATE UNIQUE INDEX uq_versions_one_open_per_document
    ON document_versions(document_id)
    WHERE status IN ('DRAFT','PENDING_APPROVAL');

-- Pointer saling menunjuk dengan versi pertama, jadi diperiksa saat COMMIT.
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

-- Penjaga integritas versi: file tidak pernah berubah, field bisnis hanya
-- berubah saat DRAFT, dan status hanya mengikuti transisi yang sah.
CREATE FUNCTION document_versions_guard() RETURNS trigger
LANGUAGE plpgsql AS $$
BEGIN
    IF (NEW.id, NEW.document_id, NEW.version_no, NEW.original_filename, NEW.object_key,
        NEW.mime_type, NEW.size_bytes, NEW.sha256, NEW.created_by, NEW.created_at)
       IS DISTINCT FROM
       (OLD.id, OLD.document_id, OLD.version_no, OLD.original_filename, OLD.object_key,
        OLD.mime_type, OLD.size_bytes, OLD.sha256, OLD.created_by, OLD.created_at) THEN
        RAISE EXCEPTION 'document_versions: file columns are immutable' USING ERRCODE = 'check_violation';
    END IF;
    IF OLD.status <> 'DRAFT'
       AND (NEW.title, NEW.description, NEW.category, NEW.metadata)
           IS DISTINCT FROM (OLD.title, OLD.description, OLD.category, OLD.metadata) THEN
        RAISE EXCEPTION 'document_versions: business fields are frozen after submit' USING ERRCODE = 'check_violation';
    END IF;
    IF NEW.status IS DISTINCT FROM OLD.status AND NOT (
           (OLD.status = 'DRAFT' AND NEW.status IN ('PENDING_APPROVAL','SUPERSEDED'))
        OR (OLD.status = 'PENDING_APPROVAL' AND NEW.status IN ('APPROVED','REJECTED','DRAFT'))) THEN
        RAISE EXCEPTION 'document_versions: invalid status transition % -> %', OLD.status, NEW.status
            USING ERRCODE = 'check_violation';
    END IF;
    RETURN NEW;
END $$;
CREATE TRIGGER trg_document_versions_guard
    BEFORE UPDATE ON document_versions
    FOR EACH ROW EXECUTE FUNCTION document_versions_guard();

-- Versi published wajib berstatus APPROVED, diperiksa saat COMMIT.
CREATE FUNCTION documents_published_guard() RETURNS trigger
LANGUAGE plpgsql AS $$
BEGIN
    IF NEW.published_version_id IS NOT NULL AND NOT EXISTS (
        SELECT 1 FROM document_versions v
        WHERE v.id = NEW.published_version_id AND v.status = 'APPROVED') THEN
        RAISE EXCEPTION 'documents: published version must be APPROVED' USING ERRCODE = 'check_violation';
    END IF;
    RETURN NULL;
END $$;
CREATE CONSTRAINT TRIGGER trg_documents_published_guard
    AFTER INSERT OR UPDATE OF published_version_id ON documents
    DEFERRABLE INITIALLY DEFERRED
    FOR EACH ROW EXECUTE FUNCTION documents_published_guard();

CREATE TABLE upload_receipts (
    actor_id        uuid NOT NULL REFERENCES users(id),
    upload_scope    varchar(64) COLLATE "C" NOT NULL,
    idempotency_key varchar(128) COLLATE "C" NOT NULL,
    request_sha256  char(64) NOT NULL,
    document_id     uuid NOT NULL,
    version_id      uuid NOT NULL,
    response_data   jsonb NOT NULL,
    created_at      timestamptz NOT NULL DEFAULT now(),
    PRIMARY KEY (actor_id, upload_scope, idempotency_key),
    FOREIGN KEY (document_id, version_id) REFERENCES document_versions(document_id, id)
);

CREATE TABLE approval_requests (
    id               uuid PRIMARY KEY,
    document_id      uuid NOT NULL REFERENCES documents(id),
    version_id       uuid NOT NULL,
    approver_id      uuid NOT NULL REFERENCES users(id),
    submitted_by     uuid NOT NULL REFERENCES users(id),
    status           varchar(24) NOT NULL
                     CHECK (status IN ('PENDING','APPROVED','REJECTED','CANCELLED')),
    submit_message   text,
    decision_comment text,
    decided_by       uuid REFERENCES users(id),
    decided_at       timestamptz,
    created_at       timestamptz NOT NULL DEFAULT now(),
    CHECK (approver_id <> submitted_by),
    CHECK ((status = 'PENDING') = (decided_at IS NULL AND decided_by IS NULL)),
    -- coalesce: CHECK menganggap NULL lolos, jadi alasan kosong harus jadi false.
    CHECK (status NOT IN ('REJECTED','CANCELLED') OR coalesce(length(btrim(decision_comment)), 0) > 0),
    FOREIGN KEY (document_id, version_id) REFERENCES document_versions(document_id, id)
);
CREATE UNIQUE INDEX uq_approval_one_pending_per_document
    ON approval_requests(document_id) WHERE status = 'PENDING';
CREATE UNIQUE INDEX uq_approval_one_terminal_per_version
    ON approval_requests(document_id, version_id) WHERE status IN ('APPROVED','REJECTED');

CREATE TABLE audit_logs (
    id            uuid PRIMARY KEY,
    actor_id      uuid REFERENCES users(id),
    action        varchar(80) NOT NULL,
    resource_type varchar(40) NOT NULL,
    resource_id   uuid,
    document_id   uuid,
    department_id uuid,
    details       jsonb NOT NULL DEFAULT '{}'::jsonb,
    request_id    varchar(100),
    ip_address    inet,
    user_agent    text,
    created_at    timestamptz NOT NULL DEFAULT now()
);

CREATE INDEX idx_documents_department_created
    ON documents(department_id, created_at DESC, id DESC) WHERE deleted_at IS NULL;
CREATE INDEX idx_documents_owner ON documents(owner_id);
CREATE INDEX idx_documents_folder ON documents(folder_id) WHERE folder_id IS NOT NULL;
CREATE INDEX idx_versions_metadata ON document_versions USING gin (metadata jsonb_path_ops);
CREATE INDEX idx_approval_document ON approval_requests(document_id, created_at DESC);
CREATE INDEX idx_approval_assignee_status ON approval_requests(approver_id, status, created_at DESC);
CREATE INDEX idx_audit_time ON audit_logs(created_at DESC, id DESC);
CREATE INDEX idx_audit_actor_time ON audit_logs(actor_id, created_at DESC);
CREATE INDEX idx_audit_document_time ON audit_logs(document_id, created_at DESC) WHERE document_id IS NOT NULL;
CREATE INDEX idx_audit_department_time ON audit_logs(department_id, created_at DESC);
CREATE INDEX idx_audit_resource_time ON audit_logs(resource_type, resource_id, created_at DESC);

-- Hak minimum akun runtime. DELETE hanya untuk mengganti role user dan
-- membersihkan sesi kedaluwarsa. Data bisnis memakai soft delete (UPDATE),
-- dan audit hanya INSERT/SELECT.
GRANT USAGE ON SCHEMA public TO doxera_api;
GRANT SELECT, INSERT, UPDATE ON departments, users, folders, documents,
    document_versions, approval_requests TO doxera_api;
GRANT SELECT, INSERT, UPDATE, DELETE ON refresh_sessions TO doxera_api;
GRANT SELECT, INSERT, DELETE ON user_roles TO doxera_api;
GRANT SELECT ON roles, permissions, role_permissions TO doxera_api;
GRANT SELECT, INSERT ON upload_receipts, audit_logs TO doxera_api;
GRANT USAGE ON SEQUENCE document_code_seq TO doxera_api;
