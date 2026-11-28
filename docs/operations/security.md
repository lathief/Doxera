# Keamanan operasional

## Identitas dan batas akses

- Scope departemen berasal dari actor terautentikasi. Selaraskan permission operasi dengan policy resource, khususnya pada list, search, detail, dan download.
- Gunakan access token pendek umur, refresh token acak yang disimpan sebagai hash, dan rotasi session. Muat status akun, departemen, dan izin dari PostgreSQL pada setiap request yang dilindungi. Tolak request bila state actor tidak dapat dipastikan. Simpan password dengan password hash yang dipilih sesuai baseline. Bootstrap admin lewat seed/CLI yang dibatasi.
- Gunakan HTTPS. Konfigurasikan trusted proxy dan CORS allowlist sesuai topologi. Batasi akses ke Swagger UI jika layanan tersedia melalui jaringan.
- Ambil kredensial dari pengelola secret atau deployment secret. Gunakan identitas database dan MinIO dengan least privilege. Audit application account menggunakan hak append-only untuk mutasi log.

## Penyimpanan dan upload

- Gunakan bucket privat. API menyimpan object dengan key immutable dan mengotorisasi/mengaudit unduhan yang di-stream.
- Batasi ukuran selama pembacaan body. Validasi ekstensi dan konten. Sanitasi filename untuk download header dan pakai `Content-Disposition: attachment` serta `X-Content-Type-Options: nosniff`.
- Baseline v1.0 memakai validasi tipe/konten dan belum memasukkan pemindaian antivirus. Gunakan file sintetis untuk demo dan fixture.
- Redaksi token, password, isi file, dan metadata sensitif dari log. Perlakukan audit dan cadangan database/object storage sebagai data internal.

Sumber kebijakan desain ada pada [Authentication & Authorization](../../SYSTEM_DESIGN.md#8-authentication--authorization) dan [threat model](../../SYSTEM_DESIGN.md#16-security-threats-dan-mitigations). Lihat [pelaporan keamanan](../../SECURITY.md) untuk status kanal pelaporan.
