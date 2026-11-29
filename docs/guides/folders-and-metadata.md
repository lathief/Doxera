# Folder dan metadata

Folder dimiliki satu departemen. Parent dan child harus berada dalam departemen yang sama. Nama sibling aktif unik dalam parent, termasuk pada root. Hapus folder dengan `DELETE /api/v1/folders/:id` setelah semua subfolder dan dokumen di dalamnya di-soft-delete. Folder yang masih berisi mengembalikan `409 FOLDER_NOT_EMPTY`. Jika folder terhapus saat upload berlangsung, metadata dokumen tidak disimpan. Rancangan API mencakup rename melalui PATCH.

Kedalaman folder maksimal 5 level. Membuat subfolder di level 5 memberi `400 VALIDATION_ERROR`. Folder tidak dapat dipindahkan pada v1.0 (ada di [backlog](../post-mvp.md)). Endpoint folder tersedia mulai M02.

Buat folder melalui `POST /api/v1/folders`. Contoh DTO berikut masih perlu dikonfirmasi melalui Swagger.

```json
{"name":"Contracts","parent_id":null}
```

Untuk menyimpan dokumen pada folder, gunakan UUID folder yang terlihat oleh actor sebagai field multipart `folder_id`. Folder melekat pada dokumen, sedangkan judul, deskripsi, `category`, dan `metadata` melekat pada setiap versi. `metadata` saat upload berupa objek key/value dalam teks JSON, sedangkan pada PATCH JSON dikirim sebagai objek. Sertakan `version_id` dari `latest_version_id` dan `draft_revision` dari respons detail current draft yang Anda edit.

```json
{
  "version_id": "3fb70443-8a54-4e65-b8b9-2fb4be9d4211",
  "draft_revision": 1,
  "title": "Vendor Contract 2026",
  "description": "Renewal agreement",
  "metadata": {
    "vendor": "PT Contoh",
    "region": "Jakarta",
    "contract_no": "CTR-001"
  }
}
```

Gunakan key stabil dan nilai string. Batasnya maksimal 20 key per versi, key 80 karakter, dan value 500 karakter. PATCH mengganti seluruh objek `metadata` bila field itu dikirim. Pencarian metadata mencocokkan key dan value secara persis, bukan sebagian. Edit metadata pada current `DRAFT`. Setelah versi diputuskan (`APPROVED` atau `REJECTED`), metadata hanya berubah lewat upload file baru (batasan v1.0). Jika PATCH menghasilkan `409 VERSION_CONFLICT`, baca detail terbaru dan terapkan ulang perubahan setelah meninjau metadata baru. Saat submit, Doxera membekukan versi itu: file, judul, deskripsi, kategori, dan metadata tidak dapat diubah lagi. [Pencarian](searching-documents.md) membaca isi versi yang terpilih untuk actor, baik draft maupun versi yang sudah diajukan. Folder tetap atribut operasional dokumen.
