# Contoh kontrak Legal

Lanjutan [panduan cepat](../getting-started/quickstart.md) setelah v1 disetujui. Akun demo ada di [SYSTEM_DESIGN §20](../../SYSTEM_DESIGN.md#20-skenario-demo-end-to-end). Semua file contoh sintetis.

| Langkah | Akun | Hasil yang diharapkan | Sejak |
| --- | --- | --- | --- |
| 1. Baca detail dan unduh dokumen Legal | `staff.finance` | `404 DOCUMENT_NOT_FOUND`, sama seperti ID yang tidak ada. Tidak muncul di list | M01a |
| 2. Upload [contract-v2.pdf](contract-v2.pdf) sebagai revisi | `staff.legal` | v2 `DRAFT`. Viewer Legal masih melihat judul dan file v1 | M01b |
| 3. Ajukan v2, lalu tolak dengan alasan | `staff.legal`, `approver.legal` | v2 `REJECTED`. Unduhan default masih v1 | M01b |
| 4. Upload [contract-v3.pdf](contract-v3.pdf), ajukan, setujui | `staff.legal`, `approver.legal` | Unduhan default menjadi v3 | M01b |
| 5. Ajukan revisi lalu batalkan | `staff.legal`, `manager.legal` | Versi kembali `DRAFT`, published tetap | M02 |
| 6. Riwayat versi, riwayat approval, audit | `manager.legal` | v1–v4 dengan statusnya, semua keputusan dan unduhan tercatat | M02 |
| 7. Cari `metadata_key=region`, `metadata_value=Jakarta` | `viewer.legal` | Dokumen ditemukan lewat metadata versi published | M03 |

Revisi memakai key baru, dan key yang sama dipakai ulang bila respons hilang:

```bash
REVISION_KEY=demo-v2-$(date -u +%Y%m%d%H%M%S)
curl --fail-with-body \
  -H "Authorization: Bearer $STAFF_TOKEN" \
  -H "Idempotency-Key: $REVISION_KEY" \
  -F 'file=@docs/examples/contract-v2.pdf;type=application/pdf' \
  "$API/documents/$DOCUMENT_ID/versions"
```
