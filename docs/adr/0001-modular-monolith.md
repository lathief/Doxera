# ADR-0001: Modular monolith dengan proses sinkron

**Konteks.** Satu organisasi, satu tim kecil, dan transaksi yang melintasi dokumen, versi, approval, dan audit.

**Keputusan.** Satu binary Go dengan modul dan batas controller → usecase → port. Upload dan approval berjalan sinkron lewat HTTP, tanpa message broker.

**Konsekuensi.**
- Transaksi lintas modul cukup satu transaksi PostgreSQL, dan debugging serta menjalankan lokal sederhana.
- Modul tidak bisa di-scale terpisah. Pekerjaan asinkron (notifikasi, OCR) menunggu M05 dan memakai outbox.
