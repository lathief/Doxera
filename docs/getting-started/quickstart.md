# Panduan cepat

> Skenario target v1.0, belum dapat dijalankan karena belum ada kode di workspace ini. Jalur ini memakai endpoint M01 saja (tanpa folder). Jalankan setelah API, migrasi, dan `make seed` tersedia. Contoh DTO login dan selector `data.id` perlu dikonfirmasi terhadap Swagger.

Siapkan layanan lewat [instalasi](installation.md), lalu jalankan contoh dari root proyek. Gunakan Legal Contributor, Legal Approver, dan [PDF sintetis v1](../examples/contract-v1.pdf). Ambil UUID approver dari direktori dengan akun contributor. Direktori memuat dua approver Legal (`manager.legal` dan `approver.legal`). Pilih salah satunya.

## 1. Login sebagai contributor dan approver

Contoh berikut memakai Bash dan `jq`. Masukkan nilai `SEED_DEMO_PASSWORD` dari `.env` Anda saat diminta. Tidak ada password default.

```bash
API=http://localhost:8080/api/v1

login() {
  local email=$1 password
  read -r -s -p "Password fixture untuk $email: " password
  printf '\n' >&2
  jq -n --arg email "$email" --arg password "$password" \
    '{email: $email, password: $password}' |
    curl --silent --show-error --fail-with-body \
      -H 'Content-Type: application/json' --data-binary @- "$API/auth/login" |
    jq -er '.data.access_token'
}

CONTRIBUTOR_TOKEN=$(login staff.legal@doxera.local)
APPROVER_TOKEN=$(login manager.legal@doxera.local)
curl --silent --show-error --fail-with-body \
  -H "Authorization: Bearer $CONTRIBUTOR_TOKEN" \
  "$API/users?eligible_approvers=true" | jq '.data'
read -r -p 'UUID Legal Approver dari daftar: ' APPROVER_ID
```

## 2. Upload draft

```bash
UPLOAD_KEY=${UPLOAD_KEY:-doxera-demo-v1-$(date -u +%Y%m%d%H%M%S)-$$}
CREATED=$(curl --silent --show-error --fail-with-body \
  -H "Authorization: Bearer $CONTRIBUTOR_TOKEN" \
  -H "Idempotency-Key: $UPLOAD_KEY" \
  -F 'file=@docs/examples/contract-v1.pdf;type=application/pdf' \
  -F 'title=Vendor Contract 2026' \
  -F 'description=Synthetic demo contract' \
  -F 'category=CONTRACT' \
  -F 'metadata={"vendor":"PT Contoh","region":"Jakarta"}' \
  "$API/documents")

printf '%s\n' "$CREATED" | jq '.data'
DOCUMENT_ID=$(printf '%s\n' "$CREATED" | jq -er '.data.id')
VERSION_ID=$(printf '%s\n' "$CREATED" | jq -er '.data.latest_version_id')
DRAFT_REVISION=$(printf '%s\n' "$CREATED" | jq -er '.data.draft_revision')
```

Respons target `201` berisi `latest_version_id`, `latest_version_no: 1`, `latest_status: "DRAFT"`, `draft_revision: 1`, dan `published_version_no: null`. Jika respons hilang, gunakan kembali `UPLOAD_KEY`, file, dan field yang sama. Upload baru yang disengaja memakai key baru.

## 3. Ajukan dan setujui

Submit membekukan versi: file, judul, deskripsi, kategori, dan metadata tidak dapat diubah lagi. Approver meninjau isi versi itu lewat `review_snapshot` pada task, lalu mengunduh file versi yang ditugaskan.

```bash
APPROVAL_ID=$(jq -n --arg id "$APPROVER_ID" --arg version "$VERSION_ID" \
  --argjson revision "$DRAFT_REVISION" \
  '{version_id: $version, draft_revision: $revision, approver_id: $id, message: "Mohon review kontrak."}' |
  curl --silent --show-error --fail-with-body \
    -H "Authorization: Bearer $CONTRIBUTOR_TOKEN" \
    -H 'Content-Type: application/json' --data-binary @- \
    "$API/documents/$DOCUMENT_ID/submit" | jq -er '.data.id')

curl --fail-with-body -H "Authorization: Bearer $APPROVER_TOKEN" "$API/approvals/tasks"
curl --fail-with-body -X POST -H "Authorization: Bearer $APPROVER_TOKEN" \
  "$API/approvals/$APPROVAL_ID/approve"
```

Periksa detail dokumen. Versi terbaru dan versi published sekarang sama-sama v1. Permintaan keputusan kedua untuk approval yang sama diharapkan menghasilkan `409 APPROVAL_ALREADY_DECIDED`.

## 4. Unduh versi published

```bash
curl --fail --output contract-published.pdf \
  -H "Authorization: Bearer $CONTRIBUTOR_TOKEN" \
  "$API/documents/$DOCUMENT_ID/download"
```

Bandingkan file yang diunduh dengan fixture memakai `cmp docs/examples/contract-v1.pdf contract-published.pdf`. Lanjutkan [skenario revisi dan akses lintas departemen](../examples/legal-contract.md) atau buka request yang sama di [Postman](../postman/README.md).
