# Rencana uji

Kasus uji v1.0 dengan ID yang dirujuk [roadmap](../../ROADMAP.md). Belum ada kode, jadi belum ada kasus yang dijalankan kecuali pemeriksaan skema `db/design-checks.sql` (C01–C11). Desain: [SYSTEM_DESIGN §18](../../SYSTEM_DESIGN.md#18-testing-strategy).

## Perintah

| Perubahan | Verifikasi |
| --- | --- |
| Go | `gofmt`, `go vet ./...`, `go test -race ./...`, `go build ./cmd/api` |
| Skema | `make db-check`, lalu migrasi up/down pada database disposable |
| PostgreSQL dan storage | `make test-integration` (`testcontainers-go`, satu database dan bucket per suite) |
| Race bisnis | Barrier atau transaksi terkontrol, bukan `sleep` |
| HTTP | `make openapi-check`, lalu [panduan cepat](../getting-started/quickstart.md) dari instalasi bersih |
| Dependensi | `govulncheck ./...` (M01a), scan image (M04) |

## Fondasi dan operasional

| ID | Milestone | Skenario | Bukti lulus |
| --- | --- | --- | --- |
| OPS-01 | M01a | Compose dari volume kosong, lalu startup ulang | `migrate` dan `init-storage` sukses sebelum API. Startup ulang idempoten |
| OPS-02 | M01a | Gagalkan `migrate` dan `init-storage` masing-masing pada project terpisah | API tidak start. Log job teredaksi |
| OPS-03 | M01a | Konfigurasi invalid: `APP_ENV` kosong, secret JWT < 32 byte, `replace-with-` di luar development, batas upload terbalik | Startup gagal dengan pesan jelas |
| OPS-04 | M01a | Liveness dan readiness sebelum seed. Hentikan PostgreSQL. Jalankan binary baru di atas skema lama | Live `200`. Ready `503` saat DB mati atau versi skema tidak cocok. Storage mati: ready tetap `200` dengan `checks.storage` gagal |
| OPS-05 | M01a | SIGTERM saat ada request biasa | Readiness `503`, jeda drain, request selesai, proses keluar `0` |
| OPS-06 | M03 | SIGTERM saat ada upload dan unduhan panjang | Transfer melewati `HTTP_SHUTDOWN_TIMEOUT` diputus dan dicatat |
| OPS-07 | M01a | Request dengan dan tanpa `X-Request-ID`, termasuk > 100 karakter | Header dan audit memuat ID yang sama. ID invalid diganti |
| OPS-08 | M01a | Login sebagai `doxera_api`: DML tabel bisnis, `UPDATE/DELETE/TRUNCATE` audit, `DELETE` dokumen, `CREATE TABLE` | DML yang diizinkan sukses. Sisanya ditolak (C11) |
| OPS-09 | M04 | Backup, restore ke project terpisah, unduh versi published | Referensi tanpa object nol, checksum sampel cocok |
| OPS-10 | M03 | Reconciliation pada bucket dengan object orphan dan upload aktif | Kandidat dilaporkan tanpa menghapus apa pun |

## Autentikasi dan admin

| ID | Milestone | Skenario | Bukti lulus |
| --- | --- | --- | --- |
| AUTH-01 | M01a | Login: email tidak ada, password salah, akun nonaktif | `401 INVALID_CREDENTIALS` identik dengan waktu respons sebanding |
| AUTH-02 | M01a | JWT `alg` `none` atau RS256, JWT kedaluwarsa | `401 UNAUTHORIZED` |
| AUTH-03 | M01a | Refresh serial dan dua refresh serentak dengan token yang sama | Satu berhasil. Yang lain `401` tanpa mencabut sesi. `sid` dan expiry tetap |
| AUTH-04 | M02 | Pakai token lama setelah masa toleransi 30 detik | Sesi dicabut, audit `AUTH_REFRESH_REUSED`, token baru juga ditolak |
| AUTH-05 | M01a | Logout lalu pakai access token lama. Logout dua kali. Refresh vs logout dengan barrier dalam dua urutan | Token lama `401`. Logout kedua `204`. Setelah logout commit tidak ada token sesi itu yang berlaku. Sesi lain tetap |
| AUTH-06 | M01b | Nonaktifkan user dengan dua sesi, lalu aktifkan kembali. Reset password | Semua token lama ditolak, juga setelah reaktivasi. Login baru berhasil |
| AUTH-07 | M01a | JWT yang sama setelah departemen atau role user diubah | Scope dan izin terbaru berlaku pada request berikutnya. DB gagal: `503` tanpa fallback |
| AUTH-08 | M01b | Lewati batas per IP+email, per email dari banyak IP, per IP dengan email berganti | Ketiganya `429 LOGIN_RATE_LIMITED` tanpa hashing. Kombinasi lain tidak terpengaruh |
| AUTH-09 | M01b | Login serentak melebihi `AUTH_HASH_CONCURRENCY` | Antre atau `503 SERVICE_BUSY`, tanpa lonjakan memori |
| AUTH-10 | M01b | Spoof `X-Forwarded-For` dari alamat di luar `TRUSTED_PROXIES` | IP yang dipakai adalah alamat koneksi |
| AUTH-11 | M01a | Seed tanpa `SEED_*`, dengan password pendek, dan di luar development | Keluar nonnol tanpa akun. Di luar development hanya departemen ADMIN dan admin |
| AUTH-12 | M01b | Admin menonaktifkan diri sendiri atau mencabut admin terakhir | `409 LAST_ADMIN` |
| AUTH-13 | M01b | Pindah departemen user yang masih memiliki dokumen aktif atau tugas pending | `409 USER_HAS_ACTIVE_WORK` |
| AUTH-14 | M01b | Direktori approver: actor sendiri, user nonaktif, lintas departemen, tanpa izin review | Hanya kandidat yang memenuhi syarat, berisi `id` dan `full_name` |

## Dokumen, upload, unduhan

| ID | Milestone | Skenario | Bukti lulus |
| --- | --- | --- | --- |
| DOC-01 | M01a | Dua create serentak, retry setelah respons hilang, key sama dengan isi berbeda | Kode unik. Retry mendapat hasil awal tanpa versi atau audit tambahan. Isi berbeda `409 UPLOAD_IDEMPOTENCY_CONFLICT` |
| DOC-02 | M01a | Paksa insert audit gagal saat upload | Versi, pointer, dan receipt tidak commit. Object dihapus hanya setelah rollback terkonfirmasi |
| DOC-03 | M01a | Put storage gagal, rollback terkonfirmasi, commit sukses tetapi konfirmasi hilang | Cleanup hanya object baru. Commit terbukti dianggap sukses. Tidak pasti: `503 UPLOAD_COMMIT_UNKNOWN` |
| DOC-04 | M01a | File tepat di batas, satu byte di atas, body multipart di atas batas, tanpa `Content-Length` | Tepat batas diterima. Lainnya `413` tanpa PutObject |
| DOC-05 | M01a | Isi semua slot upload, kirim satu lagi, batalkan satu upload aktif | Tambahan `429 UPLOAD_CAPACITY_EXCEEDED`. Staging terhapus dan slot kembali |
| DOC-06 | M01a | MIME tidak cocok dengan isi, DOCX zip bomb (> 100 MiB terdekompresi atau > 1.000 entri) | `415 UNSUPPORTED_FILE_TYPE` sebelum PutObject |
| DOC-07 | M01a | Dokumen hilang vs dokumen departemen lain vs versi tersembunyi | `404` dengan code, message, dan details identik |
| DOC-08 | M01a | Unduhan: tanpa `documents.download`, belum published, baca awal gagal, audit gagal, audit belum terkonfirmasi, unduhan valid di kedua endpoint | `403`, `409 DOCUMENT_NOT_PUBLISHED`, `503 STORAGE_UNAVAILABLE` tanpa audit, `503 AUDIT_UNAVAILABLE` tanpa byte. Unduhan valid dimulai setelah commit audit dan checksum cocok |
| DOC-09 | M01b | Revisi saat current `DRAFT`, lalu ajukan draft lama | Versi lama `SUPERSEDED`, versi baru `draft_revision = 1`. Submit lama `409 VERSION_CONFLICT` |
| DOC-10 | M01b | Dua revisi serentak, revisi saat current pending | Nomor versi unik atau konflik bersih. Saat pending `409 DOCUMENT_PENDING_APPROVAL` |
| DOC-11 | M02 | Dua PATCH dari pasangan versi dan revision yang sama | Satu commit dan menaikkan revision. Yang lain `409 VERSION_CONFLICT` tanpa audit sukses |
| DOC-12 | M02 | PATCH saat current `APPROVED` atau `REJECTED`, lalu revisi dengan `copy_from_version_no` | `409 INVALID_APPROVAL_STATE`. Revisi salinan punya key baru dan `sha256` sama |
| DOC-13 | M02 | Soft delete saat pending, dan submit vs delete serentak | Delete `409 DOCUMENT_PENDING_APPROVAL`. Hanya satu hasil konsisten yang commit |
| DOC-14 | M01a | Ubah kolom file atau field bisnis versi non-draft lewat SQL langsung | Ditolak trigger (C04, C05) |

## Approval

| ID | Milestone | Skenario | Bukti lulus |
| --- | --- | --- | --- |
| APR-01 | M01b | Ajukan ke diri sendiri, ke owner, ke pembuat versi, ke user lintas departemen atau nonaktif | `409 APPROVER_NOT_ELIGIBLE` |
| APR-02 | M01b | Approve oleh pengaju, manager yang tidak ditugaskan, dan user di luar daftar visibilitas | Terlihat tetapi bukan approver: `403 APPROVAL_NOT_ASSIGNED`. Tidak terlihat: `404 NOT_FOUND` |
| APR-03 | M01b | Approve dan reject serentak pada request yang sama | Satu commit, satu `409 APPROVAL_ALREADY_DECIDED`, satu audit keputusan |
| APR-04 | M01b | Reject tanpa alasan | `400 VALIDATION_ERROR`. Constraint DB juga menolak (C09) |
| APR-05 | M01b | Approve v1, revisi v2, reject v2, revisi v3, approve v3 | Published tetap v1 selama v2. Viewer melihat judul dan metadata v1. Setelah v3 disetujui, unduhan default memberi v3 |
| APR-06 | M01b | Submit dengan `draft_revision` lama setelah PATCH atau revisi | `409 VERSION_CONFLICT` tanpa perubahan state atau audit |
| APR-07 | M02 | Nonaktifkan approver, lalu cancel oleh pengaju dan oleh manager. Cancel tanpa izin. Akses approver lama | `CANCELLED`, versi `DRAFT` dengan revision naik, published tetap, satu audit. Approver lama kehilangan akses |
| APR-08 | M02 | Cancel vs approve dan cancel vs reject dengan barrier | Satu transaksi menang, yang lain `409` |
| APR-09 | M02 | Approver menolak v1, lalu v2 dibuat tanpa menugaskannya | Detail dan list menyembunyikan dokumen dari approver lama. Unduhan eksplisit v1 tetap bisa bila izin masih berlaku |

## Folder dan pencarian

| ID | Milestone | Skenario | Bukti lulus |
| --- | --- | --- | --- |
| FLD-01 | M02 | Delete folder bersamaan dengan pembuatan subfolder atau upload | Lock menserialkan. Folder terhapus tidak punya isi baru |
| FLD-02 | M02 | Insert SQL dokumen ke folder departemen lain, nama sibling duplikat, subfolder di level 6 | FK menolak. `409 FOLDER_NAME_CONFLICT`. `400 VALIDATION_ERROR` |
| SRCH-01 | M01a | Proyeksi list dan detail untuk viewer, owner, approver ditugaskan, departemen lain, admin global | Sesuai aturan §8.3 (C08) |
| SRCH-02 | M03 | Semua filter, sort, dan total. `q` berisi `%` dan `_` | Total sama dengan jumlah baris yang terlihat. Wildcard dicocokkan literal |
| SRCH-03 | M03 | Filter metadata dan judul yang hanya ada di draft, dicari oleh viewer | Tidak ditemukan dan tidak terhitung di total |
| SRCH-04 | M03 | `EXPLAIN (ANALYZE, BUFFERS)` list, filter, total, dan riwayat pada dataset 100.000 dokumen | Plan dan latensi dicatat. Target p95 < 200 ms |
