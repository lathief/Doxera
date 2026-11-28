# Pemecahan masalah

Ini adalah panduan diagnosis untuk kontrak v1.0. Mulai dari status HTTP, `error.code`, dan `request_id`. Gunakan log yang sudah disanitasi.

| Gejala | Pemeriksaan dan tindakan |
| --- | --- |
| Liveness aktif, readiness gagal | Cek koneksi PostgreSQL dengan login `doxera_api`, endpoint MinIO, bucket privat, dan izin baca service account |
| API tertahan setelah menambah kredensial DB | Periksa `docker compose logs init-db-role migrate`. Pastikan `POSTGRES_APP_PASSWORD` diisi dan berbeda dari password bootstrap |
| Upload `413` atau `429 UPLOAD_CAPACITY_EXCEEDED` | Periksa batas file/body atau slot staging aktif. Untuk `429`, ulangi setelah kapasitas tersedia dengan key dan isi yang sama |
| `401` setelah idle atau setelah logout | Periksa expiry access token. Sesi yang sudah logout atau dicabut menolak token lamanya. Refresh sekali dengan session yang masih valid atau login ulang |
| `429 LOGIN_RATE_LIMITED` saat login | Terlalu banyak login gagal untuk kombinasi IP dan email. Tunggu `LOGIN_WINDOW` berakhir. Hitungan di memori dan hilang saat restart |
| `make seed` menolak berjalan | Isi `SEED_ADMIN_PASSWORD` dan `SEED_DEMO_PASSWORD` (minimal 12 karakter). Akun demo hanya dibuat saat `APP_ENV=development` |
| `404` pada approval yang seharusnya ada | Approval hanya terlihat oleh pengaju, approver yang ditugaskan, manager departemen, dan admin. Request `CANCELLED` tidak memberi akses |
| `404` saat detail/download | Resource tidak ada atau tidak terlihat. Periksa ID, departemen, ownership, assignment, dan visibilitas versi |
| `403` saat detail/download atau mutasi | Resource terlihat tetapi tindakan dilarang. Periksa permission tindakan |
| `409 DOCUMENT_NOT_PUBLISHED` | Dokumen terlihat dan actor boleh mengunduh, tetapi belum ada versi published |
| `413` | Periksa ukuran file dan batas body reverse proxy, termasuk overhead multipart |
| `415` | Periksa ekstensi dan isi file. File DOCX harus berupa container Office yang sesuai |
| Upload revisi mendapat `409` | Periksa current version yang pending dan apakah upload concurrent berhasil lebih dulu |
| Keputusan mendapat `409` | Cek riwayat. Request yang sudah diputuskan menghasilkan `APPROVAL_ALREADY_DECIDED` |
| Upload timeout, `UPLOAD_COMMIT_UNKNOWN`, atau error storage | Ulangi request dengan idempotency key serta file/field yang sama. Untuk commit tak pasti, pertahankan object dan cocokkan receipt, `request_id`, `version_id`, serta `object_key` |
| Metadata ada, file hilang | Cocokkan object key yang tercatat dengan MinIO dan set backup. Verifikasi pemulihan pada lingkungan terisolasi |

Lihat [referensi error](../reference/errors.md) untuk detail status dan [deployment](deployment.md) untuk backup/restore.
