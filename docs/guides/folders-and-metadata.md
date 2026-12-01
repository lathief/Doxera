# Folder dan metadata

Tersedia mulai M02.

## Folder

- Folder milik satu departemen. Subfolder harus satu departemen dengan parent-nya.
- Kedalaman maksimal 5 level. Folder tidak bisa dipindahkan pada v1.0.
- Nama folder unik di antara sibling yang aktif, termasuk di root (`409 FOLDER_NAME_CONFLICT`).
- Hapus dengan `DELETE /api/v1/folders/:id` setelah semua isinya dihapus. Folder berisi: `409 FOLDER_NOT_EMPTY`.
- `GET /api/v1/folders` mengembalikan daftar datar dengan `parent_id`. Susun pohon di client.

```json
{"name":"Contracts","parent_id":null}
```

## Metadata

- Judul, deskripsi, kategori, dan metadata melekat pada setiap versi. Folder melekat pada dokumen.
- Metadata berupa objek dengan value string: maksimal 20 key, key 80 karakter, value 500 karakter.
- Saat upload, `metadata` dikirim sebagai teks JSON di field multipart. Saat PATCH, sebagai objek JSON dan mengganti seluruh objek.

```json
{
  "version_id": "3fb70443-8a54-4e65-b8b9-2fb4be9d4211",
  "draft_revision": 1,
  "title": "Vendor Contract 2026",
  "metadata": { "vendor": "PT Contoh", "region": "Jakarta", "contract_no": "CTR-001" }
}
```

Aturan edit dan konflik ada di [upload dan versi](document-versioning.md#edit-metadata-draft).
