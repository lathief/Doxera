# ADR-0006: Unduhan di-stream lewat API dengan audit lebih dulu

**Konteks.** Setiap unduhan harus diotorisasi dan tercatat. Presigned URL melepas kontrol setelah URL diterbitkan.

**Keputusan.** API membaca 4 KiB pertama dari storage, meng-commit audit `DOCUMENT_DOWNLOAD_STARTED`, lalu baru menulis header dan byte file. Gagal audit menghasilkan `503 AUDIT_UNAVAILABLE` tanpa byte file.

**Konsekuensi.**
- Tidak ada unduhan tanpa jejak audit, dan bucket tidak pernah publik.
- API menanggung trafik unduhan, dan unduhan panjang dibatasi `HTTP_DOWNLOAD_TIMEOUT` serta graceful shutdown.
