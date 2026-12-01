# Panduan cepat

Alur login → upload → ajukan → setujui → unduh. Membutuhkan API M01b, lalu jalankan dari root proyek setelah [instalasi](installation.md) dan seed. Contoh memakai Bash, `curl`, dan `jq`.

## 1. Login sebagai staf dan approver Legal

Masukkan nilai `SEED_DEMO_PASSWORD` dari `.env` saat diminta.

```bash
API=http://localhost:8080/api/v1

login() {
  local email=$1 password
  read -r -s -p "Password untuk $email: " password
  printf '\n' >&2
  jq -n --arg email "$email" --arg password "$password" '{email: $email, password: $password}' |
    curl --silent --show-error --fail-with-body \
      -H 'Content-Type: application/json' --data-binary @- "$API/auth/login" |
    jq -er '.data.access_token'
}

STAFF_TOKEN=$(login staff.legal@doxera.local)
APPROVER_TOKEN=$(login approver.legal@doxera.local)
APPROVER_ID=$(curl --silent --show-error --fail-with-body \
  -H "Authorization: Bearer $APPROVER_TOKEN" "$API/me" | jq -er '.data.id')
```

## 2. Upload draft

```bash
UPLOAD_KEY=demo-v1-$(date -u +%Y%m%d%H%M%S)
CREATED=$(curl --silent --show-error --fail-with-body \
  -H "Authorization: Bearer $STAFF_TOKEN" \
  -H "Idempotency-Key: $UPLOAD_KEY" \
  -F 'file=@docs/examples/contract-v1.pdf;type=application/pdf' \
  -F 'title=Vendor Contract 2026' \
  -F 'category=CONTRACT' \
  -F 'metadata={"vendor":"PT Contoh","region":"Jakarta"}' \
  "$API/documents")

DOCUMENT_ID=$(jq -er '.data.id' <<<"$CREATED")
VERSION_ID=$(jq -er '.data.latest_version_id' <<<"$CREATED")
DRAFT_REVISION=$(jq -er '.data.draft_revision' <<<"$CREATED")
```

Respons `201` menunjukkan `latest_version_no: 1`, `latest_status: "DRAFT"`, dan `draft_revision: 1`. Bila respons hilang, ulangi dengan `UPLOAD_KEY` dan field yang sama.

## 3. Ajukan dan setujui

```bash
APPROVAL_ID=$(jq -n --arg id "$APPROVER_ID" --arg v "$VERSION_ID" --argjson r "$DRAFT_REVISION" \
  '{version_id: $v, draft_revision: $r, approver_id: $id, message: "Mohon review kontrak."}' |
  curl --silent --show-error --fail-with-body \
    -H "Authorization: Bearer $STAFF_TOKEN" -H 'Content-Type: application/json' \
    --data-binary @- "$API/documents/$DOCUMENT_ID/submit" | jq -er '.data.id')

curl --silent --fail-with-body -H "Authorization: Bearer $APPROVER_TOKEN" "$API/approvals/tasks" | jq '.data'
curl --silent --fail-with-body -X POST -H "Authorization: Bearer $APPROVER_TOKEN" \
  "$API/approvals/$APPROVAL_ID/approve" | jq '.data.status'
```

Keputusan kedua pada pengajuan yang sama menghasilkan `409 APPROVAL_ALREADY_DECIDED`.

## 4. Unduh versi published

```bash
curl --fail --output contract-published.pdf \
  -H "Authorization: Bearer $STAFF_TOKEN" "$API/documents/$DOCUMENT_ID/download"
cmp docs/examples/contract-v1.pdf contract-published.pdf && echo cocok
```

Lanjutkan dengan [skenario revisi dan akses lintas departemen](../examples/legal-contract.md).
