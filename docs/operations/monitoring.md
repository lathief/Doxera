# Pemantauan, log, dan audit

| Sinyal | Yang diperiksa |
| --- | --- |
| `GET /health/live` | Proses HTTP aktif |
| `GET /health/ready` | PostgreSQL dan akses MinIO siap |
| Request dan latency per route | Status HTTP, durasi, dan request ID |
| Upload | Jumlah berhasil/gagal, ukuran file, kegagalan MinIO dan cleanup |
| Database | Latency query, pool usage, dan konflik |
| Approval | Jumlah pending/approved/rejected dan konflik keputusan |
| Reconciliation | Referensi kehilangan object dan object tanpa referensi |

Metrik di atas dapat dihitung dari log dan database atau diinstrumentasi kemudian. `slog` JSON direncanakan membawa `request_id`, `module`, `event`, ID yang relevan, dan `duration_ms`. Korelasikan error HTTP ke log dengan request ID.

Audit menyimpan actor, aksi, target, timestamp, request ID, dan detail tersanitasi. Event utama mencakup `DOCUMENT_CREATED`, `DOCUMENT_VERSION_CREATED`, `APPROVAL_SUBMITTED`, `APPROVAL_APPROVED`, `APPROVAL_REJECTED`, `APPROVAL_CANCELLED`, `DOCUMENT_DOWNLOAD_STARTED`, `USER_STATUS_CHANGED`, `USER_ROLE_CHANGED`, dan `USER_PASSWORD_RESET`. Pantau juga ukuran tabel `audit_logs` dan `upload_receipts`, karena keduanya hanya bertambah pada v1.0 dan retention-nya masuk M07. Event download dicatat setelah otorisasi dan pembacaan awal stream berhasil. Kegagalan baca awal menghasilkan `503 STORAGE_UNAVAILABLE`. Kegagalan insert audit atau commit yang belum terkonfirmasi menghasilkan `503 AUDIT_UNAVAILABLE`. Pantau kedua kode ini secara terpisah. API menunggu audit commit sebelum mengirim header file dan byte pertama. Nama event menunjukkan awal pengiriman, sehingga status penyelesaian transfer memerlukan bukti terpisah.

Periksa audit dokumen melalui `GET /api/v1/documents/:id/audits` dengan izin khusus. Admin memakai `GET /api/v1/audit-logs`. Simpan token, password, data biner, dan metadata berisi data sensitif di luar log dan audit. [Threat model dan audit](../../SYSTEM_DESIGN.md#15-error-handling-audit-dan-observability).
