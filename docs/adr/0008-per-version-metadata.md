# ADR-0008: Isi bisnis disimpan per versi dan dibekukan sejak submit

**Konteks.** Viewer harus terus melihat judul dan metadata versi published selagi draft revisi diedit. Model awal menyimpan nilai kerja di `documents`, salinan snapshot di `approval_requests`, dan metadata di tabel terpisah, sehingga proyeksi bercabang per status dan sulit diindeks.

**Keputusan.**
- `title`, `description`, `category`, `metadata` (jsonb), dan `draft_revision` adalah kolom `document_versions`.
- Field bisnis hanya berubah saat `DRAFT` dan membeku sejak `PENDING_APPROVAL`, dijaga trigger.
- Draft yang tergantikan revisi baru menjadi `SUPERSEDED`, sehingga maksimal satu versi terbuka per dokumen dan bisa dijaga indeks unik.
- Memperbaiki metadata versi yang sudah diputuskan memakai revisi `copy_from_version_no`, yang menyalin object di server tanpa unggah ulang.

**Konsekuensi.**
- Proyeksi membaca satu baris versi tanpa `CASE` per status, dan edit draft tidak pernah menyentuh versi published.
- Isi tersalin per versi. Isi draft pada saat pengajuan dibatalkan tidak diarsipkan terpisah, hanya `sha256` dan `draft_revision` di audit pengajuan.
