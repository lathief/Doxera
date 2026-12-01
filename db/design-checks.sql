-- Pemeriksaan desain untuk db/schema.sql dan db/search.sql.
-- Setiap blok gagal dengan ERROR bila invarian dilanggar. Jalankan lewat db/check.sh.
\set ON_ERROR_STOP on
\set QUIET on

-- Helper: jalankan statement dan pastikan gagal dengan SQLSTATE tertentu.
CREATE FUNCTION pg_temp.expect_error(stmt text, state text) RETURNS void
LANGUAGE plpgsql AS $$
BEGIN
    EXECUTE stmt;
    RAISE EXCEPTION 'expected % but statement succeeded: %', state, stmt;
EXCEPTION WHEN OTHERS THEN
    IF SQLSTATE <> state THEN
        RAISE EXCEPTION 'expected % but got % (%): %', state, SQLSTATE, SQLERRM, stmt;
    END IF;
END $$;

-- Fixture: departemen Legal (d1) dan Finance (d2).
INSERT INTO departments(id, code, name) VALUES
 ('00000000-0000-0000-0000-0000000000d1', 'LEGAL', 'Legal'),
 ('00000000-0000-0000-0000-0000000000d2', 'FIN', 'Finance');
INSERT INTO users(id, department_id, email, full_name, password_hash) VALUES
 ('00000000-0000-0000-0000-0000000000a1', '00000000-0000-0000-0000-0000000000d1', 'owner@x.test', 'Owner', 'h'),
 ('00000000-0000-0000-0000-0000000000a2', '00000000-0000-0000-0000-0000000000d1', 'viewer@x.test', 'Viewer', 'h'),
 ('00000000-0000-0000-0000-0000000000a3', '00000000-0000-0000-0000-0000000000d1', 'approver@x.test', 'Approver', 'h'),
 ('00000000-0000-0000-0000-0000000000a4', '00000000-0000-0000-0000-0000000000d2', 'fin@x.test', 'Fin', 'h');

-- C01: dokumen, versi pertama, dan pointer commit dalam satu transaksi (FK ditunda).
BEGIN;
INSERT INTO documents(id, code, department_id, owner_id, current_version_id) VALUES
 ('00000000-0000-0000-0000-00000000d001', 'DOX-000001', '00000000-0000-0000-0000-0000000000d1',
  '00000000-0000-0000-0000-0000000000a1', '00000000-0000-0000-0000-00000000e001');
INSERT INTO document_versions(id, document_id, version_no, original_filename, object_key, mime_type,
  size_bytes, sha256, title, category, metadata, created_by) VALUES
 ('00000000-0000-0000-0000-00000000e001', '00000000-0000-0000-0000-00000000d001', 1, 'a.pdf', 'k/e001',
  'application/pdf', 10, repeat('a', 64), 'Contract A', 'CONTRACT', '{"region":"Jakarta"}',
  '00000000-0000-0000-0000-0000000000a1');
COMMIT;

-- C02: pointer ke versi dokumen lain ditolak saat constraint diperiksa.
DO $$ BEGIN
    PERFORM pg_temp.expect_error($s$
        INSERT INTO documents(id, code, department_id, owner_id, current_version_id) VALUES
        ('00000000-0000-0000-0000-00000000d002', 'DOX-000002', '00000000-0000-0000-0000-0000000000d1',
         '00000000-0000-0000-0000-0000000000a1', '00000000-0000-0000-0000-00000000e001');
        SET CONSTRAINTS ALL IMMEDIATE $s$, '23503');
END $$;

-- C03: current_version_id wajib, metadata wajib objek, scope revisi muat.
DO $$ BEGIN
    PERFORM pg_temp.expect_error($s$
        INSERT INTO documents(id, code, department_id, owner_id) VALUES
        ('00000000-0000-0000-0000-00000000d003', 'DOX-000003', '00000000-0000-0000-0000-0000000000d1',
         '00000000-0000-0000-0000-0000000000a1') $s$, '23502');
    PERFORM pg_temp.expect_error($s$
        UPDATE document_versions SET metadata = '[1]' WHERE id = '00000000-0000-0000-0000-00000000e001' $s$, '23514');
    ASSERT length('document:00000000-0000-0000-0000-00000000d001') <= 64;
END $$;

-- C04: file tidak bisa diubah; field bisnis bisa diubah saat DRAFT.
DO $$ BEGIN
    PERFORM pg_temp.expect_error($s$
        UPDATE document_versions SET sha256 = repeat('f', 64) WHERE id = '00000000-0000-0000-0000-00000000e001' $s$, '23514');
    UPDATE document_versions SET title = 'Contract A', draft_revision = draft_revision + 1
        WHERE id = '00000000-0000-0000-0000-00000000e001';
END $$;

-- C05: submit -> approve; field bisnis membeku; published wajib APPROVED.
BEGIN;
INSERT INTO approval_requests(id, document_id, version_id, approver_id, submitted_by, status, submit_message) VALUES
 ('00000000-0000-0000-0000-00000000f001', '00000000-0000-0000-0000-00000000d001',
  '00000000-0000-0000-0000-00000000e001', '00000000-0000-0000-0000-0000000000a3',
  '00000000-0000-0000-0000-0000000000a1', 'PENDING', 'Mohon review');
UPDATE document_versions SET status = 'PENDING_APPROVAL' WHERE id = '00000000-0000-0000-0000-00000000e001';
COMMIT;
DO $$ BEGIN
    PERFORM pg_temp.expect_error($s$
        UPDATE document_versions SET title = 'Diubah saat pending' WHERE id = '00000000-0000-0000-0000-00000000e001' $s$, '23514');
    PERFORM pg_temp.expect_error($s$
        UPDATE documents SET published_version_id = '00000000-0000-0000-0000-00000000e001'
        WHERE id = '00000000-0000-0000-0000-00000000d001'; SET CONSTRAINTS ALL IMMEDIATE $s$, '23514');
    -- keputusan tanpa decided_at ditolak
    PERFORM pg_temp.expect_error($s$
        UPDATE approval_requests SET status = 'APPROVED' WHERE id = '00000000-0000-0000-0000-00000000f001' $s$, '23514');
END $$;
BEGIN;
UPDATE approval_requests SET status = 'APPROVED', decided_by = '00000000-0000-0000-0000-0000000000a3', decided_at = now()
    WHERE id = '00000000-0000-0000-0000-00000000f001';
UPDATE document_versions SET status = 'APPROVED' WHERE id = '00000000-0000-0000-0000-00000000e001';
UPDATE documents SET published_version_id = '00000000-0000-0000-0000-00000000e001'
    WHERE id = '00000000-0000-0000-0000-00000000d001';
COMMIT;

-- C06: transisi status tidak sah ditolak; pesan submit tetap ada setelah keputusan.
DO $$ BEGIN
    PERFORM pg_temp.expect_error($s$
        UPDATE document_versions SET status = 'DRAFT' WHERE id = '00000000-0000-0000-0000-00000000e001' $s$, '23514');
    ASSERT (SELECT submit_message FROM approval_requests WHERE id = '00000000-0000-0000-0000-00000000f001') = 'Mohon review';
END $$;

-- C07: revisi v2 DRAFT, lalu v3 menggantikan v2 (SUPERSEDED). Hanya satu versi terbuka.
BEGIN;
INSERT INTO document_versions(id, document_id, version_no, original_filename, object_key, mime_type,
  size_bytes, sha256, title, category, metadata, created_by) VALUES
 ('00000000-0000-0000-0000-00000000e002', '00000000-0000-0000-0000-00000000d001', 2, 'b.pdf', 'k/e002',
  'application/pdf', 11, repeat('b', 64), 'Contract B (draft)', 'CONTRACT', '{"region":"Bandung"}',
  '00000000-0000-0000-0000-0000000000a1');
UPDATE documents SET current_version_id = '00000000-0000-0000-0000-00000000e002'
    WHERE id = '00000000-0000-0000-0000-00000000d001';
COMMIT;
DO $$ BEGIN
    -- versi terbuka kedua ditolak
    PERFORM pg_temp.expect_error($s$
        INSERT INTO document_versions(id, document_id, version_no, original_filename, object_key, mime_type,
          size_bytes, sha256, title, created_by) VALUES
        ('00000000-0000-0000-0000-00000000e009', '00000000-0000-0000-0000-00000000d001', 9, 'z.pdf', 'k/e009',
         'application/pdf', 1, repeat('c', 64), 'x', '00000000-0000-0000-0000-0000000000a1') $s$, '23505');
END $$;
BEGIN;
UPDATE document_versions SET status = 'SUPERSEDED' WHERE id = '00000000-0000-0000-0000-00000000e002';
INSERT INTO document_versions(id, document_id, version_no, original_filename, object_key, mime_type,
  size_bytes, sha256, title, category, metadata, created_by) VALUES
 ('00000000-0000-0000-0000-00000000e003', '00000000-0000-0000-0000-00000000d001', 3, 'c.pdf', 'k/e003',
  'application/pdf', 12, repeat('c', 64), 'Contract C (draft)', 'CONTRACT', '{"region":"Bandung"}',
  '00000000-0000-0000-0000-0000000000a1');
UPDATE documents SET current_version_id = '00000000-0000-0000-0000-00000000e003'
    WHERE id = '00000000-0000-0000-0000-00000000d001';
COMMIT;

-- C08: proyeksi per actor.
DO $$
DECLARE r record;
BEGIN
    -- viewer: v1 APPROVED, tanpa draft_revision
    SELECT * INTO r FROM visible_documents(false, '00000000-0000-0000-0000-0000000000d1', false,
        '00000000-0000-0000-0000-0000000000a2', false);
    ASSERT r.version_no = 1 AND r.status = 'APPROVED' AND r.title = 'Contract A' AND r.draft_revision IS NULL, 'viewer';
    -- owner: v3 DRAFT dengan draft_revision 1
    SELECT * INTO r FROM visible_documents(false, '00000000-0000-0000-0000-0000000000d1', true,
        '00000000-0000-0000-0000-0000000000a1', false);
    ASSERT r.version_no = 3 AND r.status = 'DRAFT' AND r.draft_revision = 1, 'owner';
    -- departemen lain: tidak ada baris
    ASSERT NOT EXISTS (SELECT 1 FROM visible_documents(false, '00000000-0000-0000-0000-0000000000d2', true,
        '00000000-0000-0000-0000-0000000000a4', false)), 'cross-department';
    -- admin global melihat lintas departemen
    ASSERT EXISTS (SELECT 1 FROM visible_documents(true, '00000000-0000-0000-0000-0000000000d2', true,
        '00000000-0000-0000-0000-0000000000a4', false)), 'global';
    -- filter metadata memakai proyeksi: Bandung hanya cocok untuk owner
    ASSERT NOT EXISTS (SELECT 1 FROM visible_documents(false, '00000000-0000-0000-0000-0000000000d1', false,
        '00000000-0000-0000-0000-0000000000a2', false) p WHERE p.metadata @> '{"region":"Bandung"}'), 'viewer metadata';
    ASSERT EXISTS (SELECT 1 FROM visible_documents(false, '00000000-0000-0000-0000-0000000000d1', true,
        '00000000-0000-0000-0000-0000000000a1', false) p WHERE p.metadata @> '{"region":"Bandung"}'), 'owner metadata';
    -- approver lama (assignment v1) tidak melihat draft v3
    SELECT * INTO r FROM visible_documents(false, '00000000-0000-0000-0000-0000000000d1', true,
        '00000000-0000-0000-0000-0000000000a3', false);
    ASSERT r.version_no = 1, 'old approver';
END $$;

-- C09: alasan wajib untuk reject/cancel; satu PENDING per dokumen.
BEGIN;
INSERT INTO approval_requests(id, document_id, version_id, approver_id, submitted_by, status) VALUES
 ('00000000-0000-0000-0000-00000000f002', '00000000-0000-0000-0000-00000000d001',
  '00000000-0000-0000-0000-00000000e003', '00000000-0000-0000-0000-0000000000a3',
  '00000000-0000-0000-0000-0000000000a1', 'PENDING');
UPDATE document_versions SET status = 'PENDING_APPROVAL' WHERE id = '00000000-0000-0000-0000-00000000e003';
COMMIT;
DO $$ BEGIN
    PERFORM pg_temp.expect_error($s$
        INSERT INTO approval_requests(id, document_id, version_id, approver_id, submitted_by, status) VALUES
        ('00000000-0000-0000-0000-00000000f003', '00000000-0000-0000-0000-00000000d001',
         '00000000-0000-0000-0000-00000000e003', '00000000-0000-0000-0000-0000000000a3',
         '00000000-0000-0000-0000-0000000000a1', 'PENDING') $s$, '23505');
    PERFORM pg_temp.expect_error($s$
        UPDATE approval_requests SET status = 'CANCELLED', decided_by = '00000000-0000-0000-0000-0000000000a1',
        decided_at = now() WHERE id = '00000000-0000-0000-0000-00000000f002' $s$, '23514');
END $$;
-- cancel yang sah membuka kembali draft
BEGIN;
UPDATE approval_requests SET status = 'CANCELLED', decision_comment = 'Approver cuti',
    decided_by = '00000000-0000-0000-0000-0000000000a1', decided_at = now()
    WHERE id = '00000000-0000-0000-0000-00000000f002';
UPDATE document_versions SET status = 'DRAFT', draft_revision = draft_revision + 1
    WHERE id = '00000000-0000-0000-0000-00000000e003';
COMMIT;

-- C10: indeks GIN dipakai untuk containment metadata lewat fungsi proyeksi.
DO $$
DECLARE plan text := ''; line text;
BEGIN
    SET LOCAL enable_seqscan = off;  -- tabel fixture kecil; paksa planner menimbang indeks
    FOR line IN EXECUTE $q$EXPLAIN
        SELECT 1 FROM visible_documents(false, '00000000-0000-0000-0000-0000000000d1', true,
            '00000000-0000-0000-0000-0000000000a1', false) p
        WHERE p.metadata @> '{"region":"Jakarta"}'$q$ LOOP
        plan := plan || line || E'\n';
    END LOOP;
    ASSERT plan LIKE '%idx_versions_metadata%', 'GIN not used: ' || plan;
END $$;

-- C11: hak akun runtime.
SET ROLE doxera_api;
SELECT nextval('document_code_seq') \gset
INSERT INTO audit_logs(id, action, resource_type) VALUES ('00000000-0000-0000-0000-0000000000c1', 'TEST', 'test');
DO $$ BEGIN
    PERFORM pg_temp.expect_error('UPDATE audit_logs SET action = ''X''', '42501');
    PERFORM pg_temp.expect_error('DELETE FROM audit_logs', '42501');
    PERFORM pg_temp.expect_error('DELETE FROM documents', '42501');
    PERFORM pg_temp.expect_error('CREATE TABLE evil(id int)', '42501');
    PERFORM 1 FROM visible_documents(false, '00000000-0000-0000-0000-0000000000d1', false,
        '00000000-0000-0000-0000-0000000000a2', false);
END $$;
RESET ROLE;

\echo 'design-checks: all checks passed (C01-C11)'
