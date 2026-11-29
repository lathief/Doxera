# Pencarian dokumen

> Pada M01 `GET /api/v1/documents` hanya menyediakan pagination dan scope departemen. Parameter `q`, filter metadata, dan `sort` tersedia mulai M03.

Gunakan `GET /api/v1/documents`. Hasil mengikuti permission, departemen, ownership, assignment, dan visibilitas versi. Draft tanpa published version hanya tampak bagi actor yang memiliki akses unpublished. Jika current draft tidak berizin, list dan detail menampilkan versi published. Status serta ID versi yang tak terlihat tidak dipakai untuk filter, respons, atau total. Contohnya, viewer yang melihat v1 published tetap melihat `APPROVED` saat v2 draft.

| Parameter | Fungsi |
| --- | --- |
| `q` | Cari judul atau kode dokumen |
| `folder_id`, `category`, `owner_id` | Filter sesuai akses actor |
| `latest_status` | Status current jika terlihat, atau status published sebagai fallback |
| `has_published` | Filter dokumen dengan atau tanpa versi approved |
| `metadata_key` dan `metadata_value` | Cari berdasarkan pasangan metadata. Value dicocokkan persis (`region=Jakarta` tidak cocok dengan `Jakarta Selatan`) |
| `page`, `limit` | Pagination dengan target default limit 20 dan maksimum 100 |
| `sort` | Pilihan dari allowlist, misalnya `created_at_desc` atau `title_asc` |

```bash
curl --fail-with-body --get \
  -H "Authorization: Bearer $ACCESS_TOKEN" \
  --data-urlencode 'q=Vendor Contract' \
  --data-urlencode 'category=CONTRACT' \
  --data-urlencode 'metadata_key=region' \
  --data-urlencode 'metadata_value=Jakarta' \
  --data-urlencode 'page=1' --data-urlencode 'limit=20' \
  http://localhost:8080/api/v1/documents
```

Respons rancangan berisi `data`, `meta.page`, `meta.limit`, `meta.total`, dan `meta.total_pages`. Scope serta filter memakai versi yang terlihat sebelum pagination, termasuk pada total. Pencarian judul, kategori, dan metadata membaca isi versi yang terpilih untuk actor. Karena setiap versi menyimpan isinya sendiri, viewer tidak pernah menemukan dokumen berdasarkan judul atau metadata draft yang belum terlihat olehnya. Jika current tersembunyi dan published kosong, hasil list, total, dan detail mengecualikan dokumen. Akses riwayat atau unduhan spesifik tetap diperiksa per versi dalam scope dokumen aktif. Lihat [desain pencarian](../../SYSTEM_DESIGN.md#12-search-design-tanpa-elasticsearch).
