# ADR-0004: Approval satu tahap dengan review independen

**Konteks.** Approval nyata butuh pemisahan peran, tetapi workflow engine multi-tahap terlalu besar untuk v1.0.

**Keputusan.**
- Satu pengajuan menunjuk satu approver. Satu `PENDING` per dokumen dan satu hasil approve/reject per versi.
- Approver harus aktif, ditugaskan, punya `approvals.review` di departemen dokumen, dan bukan pengaju, owner, maupun pembuat versi. Diperiksa saat submit dan saat keputusan.
- Submit membawa `version_id` dan `draft_revision` agar draft yang berubah sejak dibaca tidak ikut diajukan.
- Cancel membuka kembali draft tanpa mengubah versi published.

**Konsekuensi.**
- Departemen butuh minimal dua reviewer. Seed demo menyediakan manager dan approver per departemen.
- Approval multi-tahap dan delegasi berada di luar v1.0.
