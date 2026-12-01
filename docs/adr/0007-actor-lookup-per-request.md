# ADR-0007: Actor dan sesi dibaca dari DB pada setiap request

**Konteks.** Perubahan role, departemen, status akun, dan logout harus berlaku seketika, bukan setelah access token kedaluwarsa.

**Keputusan.**
- JWT hanya membawa `sub`, `sid`, `iat`, dan `exp`. Setiap request terlindungi memuat user, permission, dan sesi `sid` dari PostgreSQL dalam satu query.
- Nonaktif dan reset password mencabut semua sesi. Tidak ada `auth_version` terpisah, karena sesi yang dicabut sudah cukup menolak token lama, juga setelah reaktivasi.
- Route logout hanya memvalidasi tanda tangan dan `exp`, sehingga logout berulang tetap `204`.

**Konsekuensi.**
- Satu query tambahan per request, dan DB menjadi dependensi autentikasi (`503` tanpa fallback ke claim).
- Alternatif yang ditolak: token opaque murni (kehilangan claim standar) dan cache lokal (jendela keusangan). Cache singkat bisa dipertimbangkan setelah pengukuran.
