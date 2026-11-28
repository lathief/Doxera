# Kontribusi

Doxera masih tahap rancangan dan belum memiliki kode. Kontribusi saat ini berupa perbaikan dokumentasi dan desain. Kode dimulai dari paket pertama di [paket kerja](docs/ai/implementation-plan.md).

## Sebelum mengubah

- Baca [desain sistem](SYSTEM_DESIGN.md), [roadmap](ROADMAP.md), [indeks dokumentasi](docs/README.md), dan [panduan agent](AGENTS.md).
- Pilih satu paket per perubahan dari [paket kerja](docs/ai/implementation-plan.md).
- Gunakan data sintetis. Jangan commit secret, dokumen nyata, atau kredensial. `.env` tidak boleh di-commit, gunakan [`.env.example`](.env.example) sebagai template.

## Aturan perubahan

- Perubahan kontrak HTTP, skema, atau policy akses harus disebarkan ke [referensi API](docs/reference/api.md), [error](docs/reference/errors.md), [database](docs/reference/database.md), panduan terkait, [Postman](docs/postman/README.md), dan [matriks verifikasi](docs/ai/verification.md).
- Catat keputusan baru di [catatan keputusan](docs/ai/decisions.md) dan hasil kerja di [worklog](docs/ai/worklog.md): berkas yang berubah, perintah yang benar-benar dijalankan, hasilnya, dan yang belum diverifikasi.
- Setelah kode ada: jalankan `gofmt`, `go vet ./...`, `go test ./...`, dan `go build ./cmd/api`. Pakai database dan bucket disposable untuk tes integrasi.

## Keamanan

Lihat [pelaporan keamanan](SECURITY.md). Jangan membuka isu publik berisi kerentanan.
