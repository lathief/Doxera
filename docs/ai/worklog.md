# Worklog Doxera

> **Koreksi status (penyelarasan dengan workspace):** entri di bawah, termasuk "M01 / Bootstrap" dan beberapa "Verifikasi" yang menyebut tes Go, Compose, dan PostgreSQL terisolasi, adalah catatan historis yang artefaknya (`cmd/api`, `internal/`, `migrations`, `compose.yaml`, `Dockerfile`, `deployments/`) **tidak ada di workspace ini**. Hasilnya tidak dapat diverifikasi dari sini. Status yang berlaku: tahap rancangan, tanpa kode. Entri terbaru ada di bagian akhir berkas.

## Bootstrap dokumentasi v1.0

- **Tujuan** — menyiapkan paket dokumentasi dengan pola Antriaga dan AlurJet untuk rancangan Doxera.
- **Artefak** — README, roadmap, panduan pengguna, referensi, operasional, template environment, koleksi Postman, dan handoff implementasi.
- **Keputusan contoh** — memakai route operasional di root server dan prefix `/api/v1` untuk endpoint bisnis. DTO yang perlu dikonfirmasi diberi label contoh. Lihat [referensi API](../reference/api.md).
- **Verifikasi statis** — Python memeriksa 134 tautan relatif dan anchor, JSON koleksi dan environment, 32 route Postman terhadap blueprint, 15 variabel Postman, 17 key konfigurasi, dan hash desain sistem. Git Bash memeriksa sintaks 8 blok Bash. Semua pemeriksaan lulus.
- **Status runtime** — tes Go, Compose, Swagger, dan smoke test API menunggu implementasi. Impor melalui aplikasi Postman belum diuji.
- **Paket awal** — [M01 / Bootstrap](implementation-plan.md).

## Penegasan health probe dan batas I/O

- **Tujuan** — menyelaraskan health probe M01, audit awal streaming, dan batas upload/staging.
- **Artefak** — blueprint, roadmap, panduan API/operasional, `.env.example`, dan matriks tes.
- **Verifikasi statis** — PowerShell memeriksa 140 tautan lokal pada 31 Markdown, tiga path fixture cURL, struktur dan hash ketiga PDF, request Postman, serta nilai konfigurasi dan kriteria I/O. Semua pemeriksaan lulus.
- **Status runtime** — tes HTTP, PostgreSQL, MinIO, dan Compose menunggu implementasi.
- **Paket berikutnya** — [M01 / Bootstrap](implementation-plan.md).

## Kontrak sesi dan cancel approval

- **Tujuan** — menjaga logout saat refresh concurrent dan menyediakan jalan keluar dari approval pending.
- **Artefak** — desain sistem, kontrak API, Postman, roadmap, panduan pengguna, dan matriks verifikasi.
- **Verifikasi statis** — PowerShell memeriksa 141 tautan lokal serta request Postman untuk logout dan cancel. Logout tidak memiliki body dan memakai bearer. Cancel memuat alasan. Skenario race tersedia dalam matriks tes.
- **Status runtime** — tes konkurensi PostgreSQL dan API belum dijalankan. Kartu fondasi tetap menjadi pekerjaan berikutnya.

## Audit M01 dan status akses

- **Tujuan** — menetapkan audit domain sejak M01 dan menyamakan respons akses di seluruh route per-resource.
- **Artefak** — blueprint, roadmap, panduan API, Postman, dan kriteria penerimaan.
- **Verifikasi statis** — PowerShell memeriksa 141 tautan lokal, skenario rollback audit, aturan status akses, dan request download di koleksi Postman. Pemeriksaan lulus.
- **Status runtime** — tes transaksi dan API belum dijalankan karena implementasi belum tersedia.

## M01 / Bootstrap

- **Tujuan** — menjalankan fondasi API dan health probe dari volume kosong sebelum seed.
- **Artefak** — `cmd/api`, `internal/config`, `internal/controller/http`, `migrations`, `compose.yaml`, `Dockerfile`, `deployments/minio.Dockerfile`, `deployments/init-bucket.sh`, dan panduan instalasi.
- **Keputusan** — API memakai kredensial MinIO khusus dengan izin pada satu bucket privat. Server dan `mc` dibangun dari tag source upstream karena pull anonim registry mengembalikan `401`. Migrasi bootstrap hanya membuat tabel `departments`.
- **Tes Go** — `go test -work -p 1 ./...`, `go vet ./...`, dan `go build -work -o <artefak-temporer> ./cmd/api` lulus pada Go 1.25.14. Konfigurasi URL database invalid menghentikan startup. Opsi `-work` menghindari penghapusan otomatis file build sementara yang terkunci di Windows.
- **Tes Compose** — `docker compose config --quiet`, `bash -n deployments/init-bucket.sh`, dan `docker compose up --build -d` lulus. Pada volume tes kosong, tabel awal ada, akses anonim dan akses akun API ke bucket lain ditolak, serta kedua probe `200` sebelum seed. `docker compose run --rm --no-deps migrate` dan `docker compose run --rm --no-deps init-bucket` dapat diulang.
- **Tes kegagalan** — konflik tabel migrasi dan kredensial root MinIO salah membuat job terkait gagal dan menahan API. Saat PostgreSQL atau MinIO dihentikan secara terpisah, atau izin akses bucket dicabut, readiness `503`, liveness `200`, dan readiness pulih ke `200` setelah dependensi atau izin dipulihkan.
- **Paket berikutnya** — skema lengkap dan seed. Uji migrasi down dan pengulangan seed mengikuti paket tersebut.

## Tindak lanjut review desain

- **Bootstrap** — Compose menjalankan `init-db-role` sebelum migrasi. API memakai login `doxera_api`, konfigurasi migrator memakai `MIGRATION_DATABASE_URL` atau kredensial bootstrap, dan migrasi 000002 memberi akses baca `departments` ke API.
- **Kontrak bisnis** — snapshot approval menjadi sumber metadata versi published. List dan detail memakai proyeksi current/published, dengan izin riwayat diperiksa per versi. Nonaktif/reset menaikkan versi autentikasi dan mencabut semua refresh session.
- **Verifikasi** — `go test -work -p 1 ./...`, `go vet ./...`, sintaks shell dan pemeriksaan konfigurasi Compose lulus. Pemeriksaan dokumen mencakup 141 tautan, contoh Bash/JSON, 34 route Postman, dan template lingkungan.
- **PostgreSQL terisolasi** — bootstrap dan migrasi berulang lulus. Upgrade 000001 ke 000002 menjaga data departemen. Provisioning menolak hak DDL yang berasal dari grant ke `PUBLIC`. Login API dapat membaca departemen dan insert/select audit fixture. PostgreSQL menolak update/delete/truncate fixture audit dan DDL dari login tersebut.
- **SQL blueprint** — DDL serta query proyeksi diuji dengan data sintetis. Viewer melihat metadata published dan filter draft tidak mengembalikan hasil. Owner melihat metadata kerja draft.
- **Status runtime** — skema bisnis, endpoint approval/search, dan invalidasi sesi masih menunggu implementasi. Pengukuran performa dilakukan saat query dan data representatif tersedia.

## Review tiga proyek — approval independen

- **Kontrak** — submit, approve, dan reject mengecualikan pengaju, owner, serta pembuat versi. Submit mencocokkan `version_id` dan `draft_revision` sebelum menyimpan snapshot. Blueprint, referensi REST, Postman, contoh submit, dan matriks tes sudah diselaraskan.
- **Bukti** — pemeriksaan Python dan `bash -n` lulus untuk 141 tautan, contoh Bash/JSON, dan 34 route Postman. `go test -work -p 1 -count=1 ./...` lulus untuk bootstrap.
- **PostgreSQL terisolasi** — DDL dan query dari blueprint lulus dengan fixture sintetis. Viewer mendapat versi published tanpa revision draft, owner mendapat revision draft, dan constraint menolak approver yang sama dengan pengaju.
- **Tahap berikutnya** — skema dan seed M01, lalu tes endpoint bisnis saat paket approval M02 tersedia.

## Review lanjutan — audit unduhan dan PATCH metadata

- **Kontrak** — unduhan published dan versi eksplisit menunggu commit audit. Audit gagal atau commit belum terkonfirmasi menghasilkan `503 AUDIT_UNAVAILABLE`. PATCH metadata memakai precondition `version_id` dan `draft_revision`.
- **Bukti** — pemeriksaan Python dan `bash -n` mencakup 141 tautan lokal serta payload PATCH dan submit pada Postman. `go test -work -p 1 -count=1 ./...` lulus untuk bootstrap.
- **Berikutnya** — skema dan seed M01, lalu uji kegagalan audit unduhan dan dua PATCH dari revision yang sama pada paket folder/upload.

Untuk setiap paket berikutnya, catat tujuan, file yang berubah, perintah aktual beserta hasil, keputusan, dan verifikasi yang masih diperlukan.

## Baseline v1.0: penyelarasan workspace dan penyederhanaan cakupan

- **Tujuan** — menyesuaikan dokumen dengan kondisi workspace (tanpa kode), menutup celah desain B1–B14 hasil review, dan menyusun roadmap jalur tipis.
- **Berkas yang berubah** — `SYSTEM_DESIGN.md`, `ROADMAP.md`, `README.md`, `AGENTS.md`, `CHANGELOG.md`, `SECURITY.md`, `docs/README.md`, `docs/faq.md`, `docs/post-mvp.md`, `docs/getting-started/{installation,quickstart}.md`, `docs/guides/{authentication,document-versioning,approval-workflow,folders-and-metadata,searching-documents}.md`, `docs/reference/{api,errors,database,configuration}.md`, `docs/operations/{deployment,monitoring,troubleshooting}.md`, `docs/ai/{implementation-plan,verification,decisions,worklog}.md`, `docs/examples/legal-contract.md`, `docs/postman/{README.md,Doxera.postman_collection.json,Doxera.local.postman_environment.json}`. Berkas baru: `CONTRIBUTING.md`, `.env.example`.
- **Keputusan** — password reset admin saja (`POST /users/:id/password-reset`). Arsip, `GET /roles`, pemindahan folder, dan `POST /me/password` ke backlog. Permission `documents.download` dan `users.read`. Upload revisi saat current `DRAFT` tanpa status baru. Visibilitas approval dibatasi (`404` untuk pihak tak berhak). Logout langsung efektif lewat pengecekan `sid` (ADR-007). Throttle login di memori. Seed dari `SEED_*` dengan dua approver per departemen demo. Timeout global read 60s dan write 300s. Argon2id saja, tanpa `422`, kedalaman folder 5. Risiko MinIO tidak dipelihara dicatat di ADR-003.
- **Penyimpangan dari rencana** — (1) kolom `upload_scope` dibuat `varchar(64)`, bukan `varchar(44)`, karena `document:` ditambah UUID 36 karakter menjadi 45 karakter. (2) Direktori approver (`GET /users?eligible_approvers=true`) tetap di M01, bukan M02, karena submit memerlukannya dan quickstart bergantung padanya. (3) Kanal di `SECURITY.md` memakai GitHub private vulnerability reporting dan kontak profil pemilik repo. Tidak ada alamat email yang dibuat. Pemilik repo perlu mengaktifkannya.
- **Perintah pemeriksaan yang dijalankan** — satu skrip Python: (a) memuat kedua JSON Postman dan lolos parse, (b) memeriksa tautan relatif dan anchor di semua Markdown (172 tautan, 0 rusak, anchor memakai perkiraan slug GitHub), (c) mencocokkan 34 route Postman dengan tabel route `docs/reference/api.md` (semua cocok), (d) mencari nilai usang (`bcrypt`, `15s`, `120s`, `archived_at`, `version:<uuid>`, `422`, `varchar(44)`). Sisa hasil pencarian (d) hanya penyebutan sengaja di CHANGELOG, backlog, keputusan, dan errors.md.
- **Belum diverifikasi** — tidak ada kode, tes, atau Compose yang dijalankan. DDL di §7.3 belum dijalankan ke PostgreSQL setelah perubahan (FK ditunda, indeks baru, `varchar(64)`). PDF contoh tidak dibuka. Isi entri worklog lama (bootstrap M01) tidak dapat diverifikasi dari workspace ini. Kebenaran klaim bahwa MinIO tidak lagi dipelihara bersumber dari README upstream pada saat pembacaan.
- **Berikutnya** — [M01 / Bootstrap](implementation-plan.md). Sebelum menulis kode, jalankan DDL §7.3 pada PostgreSQL disposable untuk memastikan FK pointer yang ditunda dan indeks baru valid.
