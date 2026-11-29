# Matriks verifikasi

> Kasus dan perintah berikut adalah target runtime. Belum ada kode, jadi belum ada kasus yang dijalankan. Catat hasil implementasi di [worklog](worklog.md). Kolom milestone ada di tabel pemetaan di akhir berkas.

| Perubahan | Verifikasi |
| --- | --- |
| Go | `gofmt` pada file yang berubah, `go vet ./...`, `go test ./...`, dan `go build ./cmd/api` saat module tersedia |
| PostgreSQL dan MinIO | `make test-integration` dengan `testcontainers-go`. Setiap suite memakai database, bucket privat, dan fixture sendiri |
| Race | `go test -race ./...` pada platform yang mendukung. Gunakan barrier atau transaksi terkontrol untuk race bisnis |
| REST dan rilis | `make openapi-check` mencocokkan route Gin dengan `api/openapi.yaml`. Postman diturunkan dari spec. Jalankan [panduan cepat](../getting-started/quickstart.md) pada instalasi bersih |
| Keamanan dependensi | `govulncheck ./...` dan scan image di CI |

## Kasus utama

| Kasus | Skenario uji | Bukti lulus |
| --- | --- | --- |
| Bootstrap dan upgrade 000001 | Jalankan Compose bersih dan ulangi startup. Ulangi dari database pada 000001 dengan `POSTGRES_APP_PASSWORD` baru. Gagalkan tiap job startup pada fixture terpisah | `init-db-role` sukses sebelum migrasi. API menunggu migrasi dan init bucket. Upgrade mempertahankan data lama dan menjalankan grant 000002 |
| Izin database runtime | Gunakan `doxera_api` untuk koneksi, baca departemen, dan insert/read audit. Uji `UPDATE`, `DELETE`, `TRUNCATE` pada fixture audit serta DDL pada skema `public` | Select departemen dan insert/read audit sukses. Mutasi audit dan DDL ditolak. Tabel migrasi dimiliki dan dikelola migrator |
| Health probe M01 | Jalankan sebelum seed, lalu putuskan PostgreSQL atau cabut akses baca bucket pada dependency test secara terpisah | Liveness tetap `200` selama proses HTTP aktif. Readiness `200` hanya jika dua dependency lulus, dan `503` saat salah satunya gagal. Tidak ada penulisan object atau kebocoran error internal |
| Cek kode dan receipt upload | Buat dua dokumen serentak, lalu uji create dan revisi dengan respons hilang, retry concurrent key sama, dan key sama/file berbeda | Kode unik buatan server stabil pada revisi. Retry sama mendapat hasil awal, tanpa versi/audit tambahan. Isi berbeda memberi `409` |
| Direktori approver | Uji actor sendiri, user nonaktif, lintas departemen, dan tanpa izin review | Daftar hanya memuat approver yang memenuhi syarat dengan `id` dan `full_name`. Submit memeriksa ulang akses |
| Audit mutasi M01 | Paksa insert audit gagal dalam transaksi upload yang menyimpan metadata, pointer, dan receipt. Ulangi pada salah satu mutasi folder | Transaksi domain gagal. Metadata, versi, pointer, receipt, dan mutasi folder yang diuji tidak commit. Object baru dibersihkan hanya setelah rollback terkonfirmasi |
| Error akses dan status download | Bandingkan dokumen hilang dengan ID dokumen/versi tersembunyi. Uji tindakan dilarang pada dokumen terlihat dan unduhan default oleh owner draft | `404` memakai code/message/details yang sama untuk resource tidak ada dan tersembunyi; tindakan dilarang `403`; owner berizin tanpa published mendapat `409 DOCUMENT_NOT_PUBLISHED` |
| Scope dan visibilitas | Legal menyiapkan draft dan published. Finance mencoba list/search/detail/download. Viewer Legal menguji draft | Scope konsisten. Viewer yang melihat v1 tetap melihat `APPROVED` ketika v2 draft. Filter `latest_status`, meta.total, dan detail/history tidak mengungkap versi v2 |
| Freshness actor | Pakai JWT yang sama sesudah akun dipindah departemen, role diubah, atau akun dinonaktifkan | Scope/izin terbaru berlaku pada request berikutnya; akun nonaktif ditolak. Jika lookup DB gagal, tidak ada fallback ke claim |
| Cabut seluruh kredensial | Login dari dua sesi, nonaktifkan/aktifkan kembali akun atau reset password. Uji refresh yang berlomba dengan pencabutan | Semua access dan refresh token lama ditolak setelah pencabutan. Login baru memakai versi autentikasi baru |
| Rotasi refresh | Refresh token yang sama secara serial dan concurrent. Uji actor nonaktif | Token lama ditolak setelah rotasi; satu refresh concurrent berlaku; `sid` dan expiry sesi tetap |
| Logout efektif langsung | Login, logout, lalu pakai access token lama pada endpoint terlindungi. Login kedua dari sesi lain | Access token dari sesi yang dicabut memberi `401` pada request berikutnya. Sesi lain tetap valid |
| Hardening login | Login dengan email tidak ada, password salah, dan akun nonaktif. Kirim login serentak melebihi `AUTH_HASH_CONCURRENCY`. Kirim JWT ber-`alg` `none` atau RS256, dan jalankan startup dengan secret kurang dari 32 byte | Ketiga kasus pertama memberi `401 INVALID_CREDENTIALS` identik dengan waktu respons sebanding. Login berlebih menunggu atau mendapat `503 SERVICE_BUSY` tanpa kehabisan memori. JWT selain HS256 memberi `401`. Startup gagal dengan pesan jelas |
| Throttle login | Kirim `LOGIN_MAX_ATTEMPTS` login gagal untuk satu kombinasi IP dan email, lalu satu lagi. Ulangi dengan email berbeda dan dengan login sukses | Percobaan melebihi batas memberi `429 LOGIN_RATE_LIMITED` tanpa memeriksa password. Kombinasi lain tidak terpengaruh. Login sukses mereset hitungan. Event gagal tercatat |
| Reset password admin | Admin memanggil `POST /users/:id/password-reset`. Coba juga tanpa `users.manage`, password pendek, dan password sama dengan email | `204`, semua sesi dan JWT lama user ditolak, login memakai password baru, audit `USER_PASSWORD_RESET` tanpa password. Yang lain `403` atau `400` |
| Seed aman | Jalankan seed tanpa `SEED_*`, dengan password pendek, dan dengan `APP_ENV` selain `development` | Seed keluar nonnol dan tidak membuat akun jika nilai kosong atau invalid. Di luar development tidak ada akun demo. Dua approver per departemen demo ada saat development. Tidak ada password default di repo |
| Permission unduh | Akun tanpa `documents.download` mengunduh dokumen atau versi yang terlihat | `403 FORBIDDEN` tanpa audit `STARTED`. Dokumen tidak terlihat tetap `404` |
| Upload saat draft | Upload v1, upload revisi tanpa mengajukan v1, lalu coba ajukan v1 | v2 menjadi current dan `draft_revision` naik. v1 tetap `DRAFT` di riwayat dan submit-nya memberi `409 VERSION_CONFLICT` |
| Visibilitas approval | Akses approval sebagai pengaju, approver ditugaskan, manager, admin, approver lama dengan request `CANCELLED`, dan viewer. Coba approve sebagai pengaju | Empat pihak pertama melihat request. Approver lama dan viewer memberi `404 NOT_FOUND` identik dengan request tidak ada. Pengaju atau manager yang approve memberi `403 APPROVAL_NOT_ASSIGNED` |
| Insert dokumen dengan FK ditunda | Insert dokumen dan versi pertama dalam satu transaksi, lalu coba commit dengan pointer ke versi yang tidak ada | Insert valid commit. Pointer tidak valid membuat COMMIT gagal tanpa baris tersisa |
| Kedalaman folder | Buat subfolder bertingkat sampai level 5 lalu level 6 | Level 5 berhasil. Level 6 memberi `400 VALIDATION_ERROR` |
| Batasan metadata versi diputuskan | PATCH metadata saat current `APPROVED` atau `REJECTED` | `409 INVALID_APPROVAL_STATE`. Perubahan hanya lewat upload file baru |
| Refresh vs logout | Dengan barrier, jalankan refresh lebih dulu lalu logout, dan ulangi dengan urutan sebaliknya. Uji logout dua kali | Sesi yang sama dicabut, semua refresh dari sesi itu ditolak setelah logout commit, sesi login lain tetap berlaku, dan logout berulang memberi `204` |
| Batas upload | Kirim file tepat batas dengan overhead multipart yang muat, file satu byte di atas batas, dan multipart yang melebihi batas request. Uji juga tanpa Content-Length | File tepat batas masuk bila konten valid. Batas yang terlampaui memberi `413` tanpa PutObject atau row baru |
| Staging concurrent | Isi seluruh slot, kirim upload tambahan, lalu batalkan satu upload aktif saat staging | Upload tambahan memberi `429 UPLOAD_CAPACITY_EXCEEDED` sebelum staging. File temporer terhapus setelah pembatalan, dan slot dapat dipakai kembali |
| Validasi konten upload | Kirim file valid lalu file dengan MIME/signature yang tidak cocok | File valid tersimpan privat dengan checksum. Konten invalid ditolak |
| Gangguan storage | Paksa Put MinIO gagal, rollback terkonfirmasi, dan kehilangan konfirmasi commit yang sebenarnya sukses. Uji juga lookup primary yang belum dapat membuktikan hasil | Cleanup hanya untuk object baru pada rollback. Object yang mungkin sudah direferensikan tetap utuh. Commit yang terbukti dianggap sukses, dan hasil belum pasti menghasilkan `503 UPLOAD_COMMIT_UNKNOWN` |
| Folder race | Delete folder bersamaan dengan insert child atau upload. Uji juga insert SQL lintas departemen | Hanya outcome yang konsisten bisa commit. Composite FK menolak lintas departemen; folder terhapus tidak mendapat isi baru |
| Revisi concurrent | Upload dua versi pada dokumen yang sama. Coba ulang saat current pending | Nomor versi unik atau conflict bersih. Upload saat pending ditolak |
| Approval scope | Uji pengaju sendiri, lintas departemen, approver nonaktif, non-assigned, dan reject tanpa alasan | Mutasi invalid ditolak. State dan audit keputusan valid tetap konsisten |
| Review independen | Editor mengajukan versi milik owner atau pembuat file yang memiliki izin review. Seed request pending untuk menguji guard keputusan | Submit, approve, dan reject menolak identitas terlarang sebelum menulis state atau audit sukses |
| PATCH metadata bersaing | Dua editor membaca versi/revision sama lalu mengubah judul | Satu PATCH commit dan menaikkan revision. PATCH kedua mendapat `409 VERSION_CONFLICT` tanpa mengubah metadata atau audit sukses |
| Revision stale | Ambil versi dan revision, lakukan PATCH efektif tanpa mengganti versi, lalu submit pasangan lama. Uji ulang setelah cancel | `409 VERSION_CONFLICT` untuk pasangan stale. Pasangan baru membekukan versi dengan isi yang ditinjau |
| Submit dan delete | Baca v1, upload v2, submit ID v1. Jalankan submit dan delete pada dokumen lain secara serentak | Submit stale memberi `409 VERSION_CONFLICT` tanpa audit sukses. Jika submit menang, delete memberi `409 DOCUMENT_PENDING_APPROVAL`. Jika delete menang, submit ditolak |
| Approval concurrent | Jalankan approve/reject untuk request pending yang sama melalui barrier | Satu keputusan commit, satu `409`, dan satu audit keputusan |
| Cancel approval dan akses | Nonaktifkan approver, lalu cancel sebagai pengaju atau pengelola yang berizin. Uji cancel tanpa izin, akses draft oleh approver lama, dan re-submit | Request `CANCELLED`, versi kembali `DRAFT`, published tetap sama, dan hanya satu audit cancel. Approver lama kehilangan akses dari assignment yang dibatalkan |
| Cancel vs keputusan | Jalankan cancel bersamaan dengan approve lalu reject pada fixture terpisah | Satu transaksi menang. Operasi kedua mendapat `409`, dan hanya satu event keputusan tersimpan |
| Isi published per versi | Submit v1 dengan judul awal, coba PATCH saat pending, approve, upload v2 dan ubah judul draft. Uji PATCH bersamaan dengan submit, serta cancel lalu submit ulang | PATCH saat pending ditolak. Isi v1 sesuai nilai yang commit sebelum submit. Viewer tetap melihat dan mencari judul serta metadata v1 sampai revisi disetujui. Edit draft v2 tidak mengubah baris v1. Cancel membuka kembali baris versi yang sama untuk diedit |
| Pointer published | Approve v1, upload v2, reject v2, lalu approve v3 | Published tetap v1 selama revisi v2. Setelah approve v3, unduhan default memberi v3 |
| Assignment historis | Approver menolak v1, lalu uploader membuat v2 tanpa menugaskan approver lama. Ulangi untuk assignment lama yang dibatalkan | Saat published kosong, detail/list menyembunyikan dokumen dari approver lama. Riwayat dan unduhan eksplisit hanya mengembalikan v1 untuk assignment non-cancel dengan izin aktif |
| Query plan | Jalankan `EXPLAIN (ANALYZE, BUFFERS)` untuk list, search, count dan riwayat pada distribusi departemen representatif | Catat query plan dan latency sebelum menambah indeks. Uji pemakaian indeks unik untuk riwayat versi per dokumen |
| ZIP bomb DOCX | Unggah DOCX kecil yang mengembang melebihi 100 MiB atau berisi lebih dari 1.000 entri | Upload ditolak `415 UNSUPPORTED_FILE_TYPE` sebelum PutObject, tanpa memori atau disk staging melonjak |
| Graceful shutdown | Kirim SIGTERM saat ada request biasa, upload, dan unduhan streaming aktif | Readiness langsung `503`. Request biasa selesai. Transfer yang melewati `HTTP_SHUTDOWN_TIMEOUT` diputus dan tercatat. Proses keluar `0` |
| Request ID | Kirim request dengan dan tanpa `X-Request-ID`, termasuk nilai lebih dari 100 karakter | Respons dan audit memuat ID yang sama. Nilai invalid diganti ID buatan server |
| Migrasi dan pemulihan | Jalankan migrasi pada database kosong. Restore database dan MinIO pada lingkungan terpisah | Constraint aktif, referensi object dan checksum sampel cocok, liveness/readiness sehat |
| Audit download | Uji akses ditolak, gagal baca awal, insert audit gagal saat MinIO sehat, commit audit belum terkonfirmasi, dan download valid pada kedua endpoint | Akses ditolak atau gagal baca awal tidak mencatat `STARTED`. Gagal audit menghasilkan `503 AUDIT_UNAVAILABLE` dan menutup stream tanpa header unduhan atau byte file. Download valid memulai respons setelah commit audit dan mempertahankan byte file |

## Pemetaan kasus ke milestone

| Milestone | Kasus |
| --- | --- |
| M01 | Bootstrap dan upgrade 000001, izin database runtime, health probe, kode dan receipt upload, direktori approver, audit mutasi (dokumen, submit, approve, reject, user), error akses dan status download, scope dan visibilitas (list/detail/download), freshness actor, cabut seluruh kredensial, rotasi refresh, refresh vs logout, logout efektif langsung, hardening login, throttle login, ZIP bomb DOCX, graceful shutdown, request ID, reset password admin, seed aman, permission unduh, batas upload, staging concurrent, validasi konten upload, gangguan storage, insert dokumen dengan FK ditunda, review independen, approval concurrent (approve vs reject), audit download |
| M02 | Folder race, kedalaman folder, revisi concurrent, upload saat draft, PATCH metadata bersaing, revision stale, submit dan delete, cancel approval dan akses, cancel vs keputusan, isi published per versi, pointer published, assignment historis, visibilitas approval, batasan metadata versi diputuskan |
| M03 | Query plan, migrasi dan pemulihan (restore), reconciliation, scope search |
| M04 | Quickstart dari lingkungan bersih dan sinkronisasi artefak API |

Bandingkan hasil dengan [desain sistem](../../SYSTEM_DESIGN.md#18-testing-strategy) dan [kriteria rilis](../../ROADMAP.md).
