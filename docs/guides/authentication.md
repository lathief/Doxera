# Autentikasi dan izin

## Login dan sesi

1. `POST /api/v1/auth/login` dengan `{"email", "password"}` mengembalikan access token (default 15 menit) dan refresh token (umur sesi 7 hari sejak login).
2. Kirim access token di `Authorization: Bearer <token>`.
3. Saat access token kedaluwarsa, kirim `{"refresh_token"}` ke `POST /api/v1/auth/refresh`. Simpan pasangan token baru dan buang yang lama.
4. `POST /api/v1/auth/logout` tanpa body mencabut sesi saat ini. Respons `204`, juga bila diulang. Setelah itu access token dan refresh token sesi itu ditolak. Sesi di perangkat lain tetap berlaku.

Perilaku yang perlu diketahui client:

- Email salah, password salah, dan akun nonaktif sama-sama menghasilkan `401 INVALID_CREDENTIALS`.
- Terlalu banyak percobaan gagal menghasilkan `429 LOGIN_RATE_LIMITED` selama hingga 15 menit.
- Mengirim refresh token lama lebih dari 30 detik setelah dirotasi dianggap pencurian, dan sesi dicabut. Jangan mengulang refresh dengan token yang sudah diganti.
- Perubahan role, departemen, atau status akun berlaku pada request berikutnya, tanpa menunggu token kedaluwarsa.
- Saat akun dinonaktifkan atau password direset admin, semua sesi dicabut. Setelah diaktifkan kembali, user harus login ulang.

## Password

- 12–128 karakter, tidak boleh sama dengan email.
- Admin menetapkan password baru lewat `POST /api/v1/users/:id/password-reset` dengan `{"new_password"}`. User belum bisa mengganti password sendiri pada v1.0.

## Role dan permission

| Role | Untuk |
| --- | --- |
| `SYSTEM_ADMIN` | Departemen, user, role, audit lintas departemen |
| `DEPT_MANAGER` | Semua dokumen dan folder di departemennya, membatalkan pengajuan, meninjau bila ditugaskan |
| `CONTRIBUTOR` | Mengunggah, mengedit dokumen milik sendiri, mengajukan |
| `APPROVER` | Meninjau pengajuan yang ditugaskan |
| `VIEWER` | Membaca dan mengunduh versi resmi |

Otorisasi selalu memakai permission, bukan nama role. Tabel lengkap ada di [SYSTEM_DESIGN §8.2](../../SYSTEM_DESIGN.md#82-roles).

- Dokumen hanya terlihat di departemen pemiliknya, kecuali bagi admin.
- Draft hanya terlihat oleh owner, approver yang sedang ditugaskan, manager departemen, dan admin.
- Owner, manager departemen, dan admin boleh mengedit dokumen. Bila owner dinonaktifkan, manager melanjutkan.

Lihat [error HTTP](../reference/errors.md) untuk arti `401`, `403`, dan `404`.
