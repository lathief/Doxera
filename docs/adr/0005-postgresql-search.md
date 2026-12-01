# ADR-0005: Pencarian di PostgreSQL lewat fungsi proyeksi

**Konteks.** List, filter, dan total harus memakai versi yang terlihat oleh actor. Menyalin aturan visibilitas ke setiap query rawan berbeda.

**Keputusan.**
- Aturan visibilitas ditulis sekali sebagai fungsi SQL `visible_documents(...)` ([`db/search.sql`](../../db/search.sql)), ditandai `STABLE` agar di-inline planner.
- Repository menambahkan filter di luar fungsi hanya bila parameternya dikirim, dan list serta total memakai filter yang sama.
- Metadata dicocokkan persis lewat `@>` dengan indeks GIN.

**Konsekuensi.**
- Tidak ada Elasticsearch, dan indeks tetap terpakai (diverifikasi `design-checks.sql` C10).
- Pencarian substring pada metadata tidak didukung. Indeks trigram untuk judul ditambah hanya setelah pengukuran di M03.
