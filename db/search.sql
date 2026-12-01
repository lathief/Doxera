-- Doxera v1.0: proyeksi dokumen yang terlihat oleh actor (sumber tunggal).
-- Fungsi SQL STABLE ini di-inline oleh planner, jadi indeks pada tabel di
-- bawahnya tetap terpakai. Repository menambahkan filter, ORDER BY, LIMIT,
-- dan query total di luar fungsi (lihat contoh di akhir berkas).
--
-- Parameter berasal dari hasil otorisasi yang dibaca dari PostgreSQL:
--   p_global           permission scope.all_departments
--   p_department       departemen actor
--   p_read_unpublished permission versions.read_unpublished
--   p_actor            ID actor
--   p_manager          permission documents.manage_department
CREATE FUNCTION visible_documents(
    p_global boolean, p_department uuid, p_read_unpublished boolean,
    p_actor uuid, p_manager boolean)
RETURNS TABLE (
    id uuid, code varchar, department_id uuid, folder_id uuid, owner_id uuid,
    created_at timestamptz, version_id uuid, version_no integer, status varchar,
    title varchar, description text, category varchar, metadata jsonb,
    draft_revision bigint, published_version_id uuid)
LANGUAGE sql STABLE AS $$
    SELECT d.id, d.code, d.department_id, d.folder_id, d.owner_id, d.created_at,
           v.id, v.version_no, v.status, v.title, v.description, v.category, v.metadata,
           CASE WHEN v.status = 'DRAFT' THEN v.draft_revision END,
           d.published_version_id
    FROM documents d
    JOIN document_versions v ON v.document_id = d.id AND v.id = CASE
        WHEN p_read_unpublished AND (
            p_global OR d.owner_id = p_actor OR p_manager OR EXISTS (
                SELECT 1 FROM approval_requests a
                WHERE a.document_id = d.id AND a.version_id = d.current_version_id
                  AND a.approver_id = p_actor AND a.status <> 'CANCELLED'))
        THEN d.current_version_id
        ELSE d.published_version_id
    END
    WHERE d.deleted_at IS NULL
      AND (p_global OR d.department_id = p_department)
$$;

GRANT EXECUTE ON FUNCTION visible_documents(boolean, uuid, boolean, uuid, boolean) TO doxera_api;

-- Contoh query list dan total yang disusun repository. Setiap filter hanya
-- ditambahkan bila parameternya dikirim client (tanpa pola "$n IS NULL OR").
--
-- SELECT id, code, title, version_id, version_no, status, draft_revision,
--        (published_version_id IS NOT NULL) AS has_published
-- FROM visible_documents($1, $2, $3, $4, $5) p
-- WHERE (p.title ILIKE '%' || $6 || '%' ESCAPE '\'  -- q: wildcard di-escape aplikasi
--        OR p.code ILIKE '%' || $6 || '%' ESCAPE '\')
--   AND p.category = $7                              -- category
--   AND p.metadata @> jsonb_build_object($8::text, $9::text)  -- metadata, GIN
-- ORDER BY p.created_at DESC, p.id DESC              -- sort dari allowlist
-- LIMIT $10 OFFSET $11;
--
-- SELECT count(*) FROM visible_documents($1, $2, $3, $4, $5) p WHERE <filter sama>;
