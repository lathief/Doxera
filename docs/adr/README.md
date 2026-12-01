# Architecture Decision Records

Format: konteks, keputusan, konsekuensi. Keputusan yang berubah ditandai _Diganti_ dengan tautan ke ADR penggantinya.

| ADR | Keputusan |
| --- | --- |
| [0001](0001-modular-monolith.md) | Modular monolith dengan proses sinkron |
| [0002](0002-postgresql-pgx.md) | PostgreSQL dan pgx tanpa ORM |
| [0003](0003-object-storage.md) | Object storage kompatibel S3, Garage untuk lokal |
| [0004](0004-single-step-approval.md) | Approval satu tahap dengan review independen |
| [0005](0005-postgresql-search.md) | Pencarian di PostgreSQL lewat fungsi proyeksi |
| [0006](0006-streaming-download.md) | Unduhan di-stream lewat API dengan audit lebih dulu |
| [0007](0007-actor-lookup-per-request.md) | Actor dan sesi dibaca dari DB pada setiap request |
| [0008](0008-per-version-metadata.md) | Isi bisnis disimpan per versi dan dibekukan sejak submit |
