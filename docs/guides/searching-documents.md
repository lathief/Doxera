# Pencarian dokumen

`GET /api/v1/documents` mengembalikan dokumen yang boleh Anda lihat. Pada M01a hanya pagination dan scope departemen. Filter dan sort tersedia mulai M03.

Untuk setiap dokumen, hasil memakai versi current bila Anda boleh melihatnya, selain itu versi published. Dokumen tanpa keduanya tidak muncul. Filter dan total memakai versi yang sama, jadi viewer tidak pernah menemukan dokumen lewat judul atau metadata draft.

| Parameter | Fungsi |
| --- | --- |
| `q` | Bagian judul atau kode dokumen. `%` dan `_` dicocokkan apa adanya |
| `folder_id`, `category`, `owner_id` | Kecocokan persis |
| `latest_status` | Status versi yang ditampilkan |
| `has_published` | `true` atau `false` |
| `metadata_key`, `metadata_value` | Kecocokan persis: `region=Jakarta` tidak cocok dengan `Jakarta Selatan` |
| `department_id` | Hanya untuk admin |
| `sort` | `created_at_desc` (default) atau `title_asc` |
| `page`, `limit` | Default 1 dan 20, maksimal 100 |

```bash
curl --fail-with-body --get \
  -H "Authorization: Bearer $ACCESS_TOKEN" \
  --data-urlencode 'q=Vendor Contract' \
  --data-urlencode 'metadata_key=region' --data-urlencode 'metadata_value=Jakarta' \
  http://localhost:8080/api/v1/documents
```

Desain query ada di [SYSTEM_DESIGN §12](../../SYSTEM_DESIGN.md#12-search-design-tanpa-elasticsearch).
