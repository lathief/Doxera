# ADR-0003: Object storage kompatibel S3, Garage untuk lokal

**Konteks.** File tidak disimpan di PostgreSQL. Rencana awal memakai MinIO, tetapi edisi komunitasnya berhenti menerbitkan image dan diarsipkan pada 2026, sehingga membangunnya dari source berarti build lambat dan tanpa patch keamanan.

**Keputusan.**
- Aplikasi hanya bergantung pada API S3 lewat AWS SDK for Go v2, di balik port `ObjectStorage`. Konfigurasi memakai `S3_*`.
- Compose lokal dan integration test memakai [Garage](https://garagehq.deuxfleurs.fr/) (image resmi `dxflrs/garage`, tag dipin) sebagai satu node.
- `init-storage` membuat bucket privat dan mengimpor key API yang hanya diizinkan membaca dan menulis bucket itu.

**Konsekuensi.**
- Tidak ada langkah build storage, dan backend S3 lain (SeaweedFS, layanan cloud) dapat menggantikannya lewat konfigurasi.
- Garage tidak mendukung object lock, jadi immutability dijamin aplikasi dan trigger DB. Key API tetap bisa menghapus object karena dibutuhkan untuk kompensasi upload.
- Garage berlisensi AGPLv3 dan dipakai sebagai layanan terpisah tanpa modifikasi.
- Perintah CLI Garage untuk `init-storage` diverifikasi pada tag yang dipin sebelum M01a.
