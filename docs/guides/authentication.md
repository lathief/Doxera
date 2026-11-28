# Autentikasi dan izin

Login dengan email dan password melalui `POST /api/v1/auth/login`. Gunakan access JWT pada header `Authorization: Bearer <access_token>`. Access token berumur pendek. Contoh konfigurasi memakai `15m` untuk access token dan `168h` untuk refresh token.

`POST /api/v1/auth/refresh` menerima refresh session yang masih valid. Saat sukses, simpan token baru dan buang token lama. Server memperbarui hash pada row sesi yang sama. Masa berlaku refresh dihitung sejak login. `POST /api/v1/auth/logout` memakai access JWT bearer tanpa body dan mencabut sesi dari claim `sid`. Jika refresh selesai lebih dulu, hasil rotasinya ikut dicabut. Logout berulang dengan access token yang masih valid mengembalikan `204`. Setelah logout commit, access token dari sesi itu ditolak `401` pada request berikutnya karena server memeriksa sesi `sid` pada setiap request. Unduhan yang sudah mulai streaming tidak diputus. User nonaktif tidak dapat login, refresh, atau memakai access token pada request berikutnya. Pada setiap request yang dilindungi, server membaca status aktif, departemen, dan izin saat ini dari PostgreSQL setelah memvalidasi JWT. Perubahan akun yang telah commit berlaku pada request berikutnya. Jika PostgreSQL tidak dapat memberi state actor, request gagal dengan `503`.

Saat akun dinonaktifkan atau password direset, server menaikkan versi autentikasi user dan mencabut seluruh refresh session. Access JWT dengan claim `av` lama juga ditolak. Setelah reaktivasi, login kembali untuk mendapatkan kredensial baru.

Admin mereset password lewat `POST /api/v1/users/:id/password-reset` dengan body `{"new_password": "..."}` dan menerima `204`. Password harus 12–128 karakter dan tidak boleh sama dengan email. User tidak dapat mengganti password sendiri pada v1.0 (ada di [backlog](../post-mvp.md)).

Login dibatasi: setelah `LOGIN_MAX_ATTEMPTS` (default 5) percobaan gagal dalam `LOGIN_WINDOW` (default 15 menit) untuk kombinasi IP dan email yang sama, login berikutnya mendapat `429 LOGIN_RATE_LIMITED`. Hitungan disimpan di memori per instance, jadi hilang saat restart dan tidak dibagi antar instance.

Contoh bentuk JSON login dan refresh. Nama field serta envelope token masih perlu dikonfirmasi saat implementasi.

```json
{"email":"staff.legal@doxera.local","password":"<password-fixture>"}
```

```json
{"refresh_token":"<refresh-token>"}
```

## Role dan scope

| Role | Cakupan rancangan |
| --- | --- |
| `SYSTEM_ADMIN` | User, role, audit, dan akses lintas departemen sesuai policy |
| `DEPT_MANAGER` | Dokumen departemen. Review memerlukan permission dan penugasan sesuai policy |
| `CONTRIBUTOR` | Upload, edit dokumen milik sendiri atau sesuai izin, dan ajukan untuk review |
| `APPROVER` | Review request yang ditugaskan pada departemen yang sama |
| `VIEWER` | Baca dan unduh versi published dalam departemennya |

Izin penting: `documents.read` untuk melihat, `documents.download` untuk mengunduh, `users.read` untuk daftar user, dan `users.manage` untuk mengelola user. Tabel role → permission lengkap ada di [desain sistem §8.2](../../SYSTEM_DESIGN.md#82-roles). Akun demo menyediakan dua approver per departemen.

Izin operasi dan akses pada resource diperiksa bersama. Untuk membaca draft, gunakan akun owner, assigned approver, atau akun yang memenuhi policy unpublished. Actor yang memutuskan approval harus ditugaskan, aktif, dan berbeda dari pengaju. Akses list/search mengikuti scope yang sama dengan detail/download. Lihat [error HTTP](../reference/errors.md) untuk perilaku `401`, `403`, dan `404`.
