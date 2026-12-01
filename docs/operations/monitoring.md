# Pemantauan

| Sinyal | Sejak | Sumber |
| --- | --- | --- |
| Liveness dan readiness | M01a | `/health/live`, `/health/ready` (database, versi skema, status storage) |
| Log request dengan `request_id` | M01a | Log JSON: route template, status, durasi, actor |
| Audit | M01a | `audit_logs`, dibaca lewat `/documents/:id/audits` dan `/audit-logs` |
| Request, latensi, error per route | M03 | `/metrics` di `METRICS_ADDR` |
| Upload sukses/gagal dan byte | M03 | `/metrics` |
| Approval per status | M03 | `/metrics` |
| Kegagalan storage dan cleanup | M03 | `/metrics` dan log |
| Pool DB | M03 | `/metrics` |
| Login yang dibatasi | M03 | `/metrics` dan audit `AUTH_LOGIN_THROTTLED` |
| Object orphan | M03 | Laporan reconciliation |

Yang perlu diawasi:

- `503 STORAGE_UNAVAILABLE` dan `503 AUDIT_UNAVAILABLE` secara terpisah. Yang kedua berarti unduhan ditolak karena audit gagal.
- `AUTH_REFRESH_REUSED` di audit, yang menandakan kemungkinan token dicuri.
- Ukuran tabel `audit_logs` dan `upload_receipts`.

Daftar event audit ada di [SYSTEM_DESIGN §15.2](../../SYSTEM_DESIGN.md#152-audit).
