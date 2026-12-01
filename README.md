# Doxera

**Self-hosted document management and approval backend in Go.** Departments store documents with immutable version history, submit a version to an independent reviewer, and keep serving the last approved version while a revision is in progress. Every change and every download is audited in the same PostgreSQL transaction as the change itself.

Stack: Go · Gin · PostgreSQL 18 (pgx) · S3-compatible object storage (Garage locally) · Docker Compose.

> **Status:** design baseline. The schema and search projection are written and tested (`bash db/check.sh`). Application code starts at milestone M01a, see the [roadmap](ROADMAP.md).

---

## Masalah dan pengguna

Di banyak perusahaan, dokumen resmi tersebar di folder bersama dan persetujuannya terjadi lewat chat. Tidak jelas versi mana yang berlaku, siapa yang menyetujui, dan siapa yang pernah mengunduhnya. Doxera ditujukan untuk staf yang mengunggah dokumen, reviewer yang menyetujui, manager departemen, viewer yang hanya membaca versi resmi, dan admin. Persona lengkap ada di [desain sistem §1.1](SYSTEM_DESIGN.md#11-persona).

## Keputusan desain utama

| Keputusan | Alasan | Harga yang dibayar |
| --- | --- | --- |
| Isi bisnis disimpan per versi dan dibekukan saat diajukan ([ADR-0008](docs/adr/0008-per-version-metadata.md)) | Viewer melihat versi resmi selagi draft diedit, tanpa tabel snapshot | Metadata tersalin per versi |
| Invarian versi dijaga trigger dan constraint, bukan hanya kode ([ADR-0002](docs/adr/0002-postgresql-pgx.md)) | Bug aplikasi tidak bisa mengubah file atau versi yang sudah beku | Logika di database harus diuji sendiri |
| Actor dan sesi dibaca dari DB setiap request ([ADR-0007](docs/adr/0007-actor-lookup-per-request.md)) | Logout, nonaktif, dan perubahan role berlaku seketika | Satu query per request, DB jadi dependensi auth |
| Upload: object storage dulu, lalu satu transaksi DB dengan receipt idempotensi | Retry aman, dan tidak ada metadata tanpa file | Object orphan mungkin, dilaporkan reconciliation |
| Unduhan di-stream lewat API, audit di-commit sebelum byte pertama ([ADR-0006](docs/adr/0006-streaming-download.md)) | Tidak ada unduhan tanpa jejak | API menanggung trafik unduhan |

## Siklus versi

```mermaid
stateDiagram-v2
    [*] --> DRAFT: upload
    DRAFT --> PENDING_APPROVAL: submit
    DRAFT --> SUPERSEDED: revisi baru
    PENDING_APPROVAL --> APPROVED: approve (jadi versi published)
    PENDING_APPROVAL --> REJECTED: reject (published tetap)
    PENDING_APPROVAL --> DRAFT: cancel
```

## Alur upload

```mermaid
sequenceDiagram
    participant C as Client
    participant A as API
    participant S as Object storage
    participant D as PostgreSQL
    C->>A: POST /documents + Idempotency-Key
    A->>D: receipt sudah ada? kembalikan hasil awal
    A->>S: PutObject (key unik per versi)
    A->>D: BEGIN dokumen + versi + receipt + audit COMMIT
    A-->>C: 201
    Note over A,S: rollback terkonfirmasi: hapus object baru<br/>commit tidak pasti: cek receipt, jangan hapus
```

## Mencoba sekarang

```bash
bash db/check.sh
```

Perintah ini menerapkan skema ke PostgreSQL 18 sementara dan menjalankan 11 pemeriksaan invarian, termasuk transisi status, pointer versi, proyeksi per actor, dan hak akun runtime. Butuh Docker dan Bash.

## Batasan v1.0

- Satu organisasi, approval satu tahap, tanpa berbagi lintas departemen.
- Tanpa notifikasi, OCR, antivirus, dan tanda tangan digital.
- Pencarian metadata hanya exact match.

Daftar lengkap ada di [desain sistem §19](SYSTEM_DESIGN.md#19-operasional-dan-batasan) dan [backlog](docs/post-mvp.md).

## Dokumentasi

[Indeks dokumentasi](docs/README.md) · [Desain sistem](SYSTEM_DESIGN.md) · [Roadmap](ROADMAP.md) · [ADR](docs/adr/) · [Kontribusi](CONTRIBUTING.md) · [Keamanan](SECURITY.md) · Lisensi [MIT](LICENSE)
