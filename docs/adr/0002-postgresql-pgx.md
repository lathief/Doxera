# ADR-0002: PostgreSQL dan pgx tanpa ORM

**Konteks.** Kebenaran sistem bergantung pada row lock, urutan lock, constraint parsial, dan FK yang ditunda.

**Keputusan.** PostgreSQL 18 dengan pgx v5 dan SQL eksplisit. Invarian yang bisa dijaga database (pointer versi, versi terbuka tunggal, transisi status, kolom file immutable, hak akun runtime) ditulis sebagai constraint dan trigger di [`db/schema.sql`](../../db/schema.sql).

**Konsekuensi.**
- Lock dan batas transaksi terlihat di code review, dan bug usecase tidak bisa merusak versi yang sudah beku.
- Lebih banyak SQL manual. Logika di trigger harus diuji (`db/design-checks.sql`) dan tetap diimbangi pemeriksaan usecase agar error ke client bertipe jelas.
