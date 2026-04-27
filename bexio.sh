#!/usr/bin/env bash
set -euo pipefail

# =========================
# CONFIG / CLI ARGS
# =========================

API_TOKEN=""
CSV_FILE=""
DRY_RUN=false

while [[ $# -gt 0 ]]; do
  case $1 in
    --file)
      CSV_FILE="$2"
      shift 2
      ;;
    --token)
      API_TOKEN="$2"
      shift 2
      ;;
    --dry-run)
      DRY_RUN=true
      shift
      ;;
    *)
      echo "Unknown argument: $1"
      exit 1
      ;;
  esac
done

# fallback env support
API_TOKEN="${API_TOKEN:-${API_TOKEN:-}}"

if [[ -z "$API_TOKEN" ]]; then
  echo "ERROR: API_TOKEN missing (use --token or export API_TOKEN)"
  exit 1
fi

if [[ -z "$CSV_FILE" ]]; then
  echo "ERROR: --file is required"
  exit 1
fi

# expand path safely
CSV_FILE=$(eval echo "$CSV_FILE")

if [[ ! -f "$CSV_FILE" ]]; then
  echo "ERROR: file not found: $CSV_FILE"
  exit 1
fi

# =========================
# STATIC CONFIG (BEXIO IDs)
# =========================

USER_ID=14
STATUS_ID=3
CLIENT_SERVICE_ID=5
CONTACT_ID=20
SUB_CONTACT_ID=37

# =========================
# PSP MAPPING
# =========================

declare -A PSP_PROJECT
declare -A PSP_PACKAGE

PSP_PROJECT["KV02-00787.006.002.004"]=7
PSP_PACKAGE["KV02-00787.006.002.004"]=122

PSP_PROJECT["KV02-02497.001.002"]=23
PSP_PACKAGE["KV02-02497.001.002"]=183

PSP_PROJECT["KV02-02497.001.001"]=23
PSP_PACKAGE["KV02-02497.001.001"]=182

PSP_PROJECT["KV02-02369.001.001"]=46
PSP_PACKAGE["KV02-02369.001.001"]=169

# =========================
# FALLBACK (name match)
# =========================

declare -A FALLBACK_PROJECT
declare -A FALLBACK_PACKAGE

FALLBACK_PROJECT["Core-IT"]=7
FALLBACK_PACKAGE["Core-IT"]=122

# =========================
# RESOLVER FUNCTION
# =========================

resolve_mapping() {
  local psp="$1"
  local name="$2"

  PROJECT_ID=""
  PACKAGE_ID=""

  # 1. PSP match (highest priority)
  if [[ -n "${PSP_PROJECT[$psp]:-}" ]]; then
    PROJECT_ID="${PSP_PROJECT[$psp]}"
    PACKAGE_ID="${PSP_PACKAGE[$psp]}"
    return
  fi

  # 2. fallback by name
  for key in "${!FALLBACK_PROJECT[@]}"; do
    if echo "$name" | grep -qi "$key"; then
      PROJECT_ID="${FALLBACK_PROJECT[$key]}"
      PACKAGE_ID="${FALLBACK_PACKAGE[$key]}"
      return
    fi
  done
}

# =========================
# CSV PROCESSING
# =========================

echo "Processing file: $CSV_FILE"

tail -n +2 "$CSV_FILE" | while IFS=';' read -r \
PersNr Name SendStelle Datum EmpfAuftrag Kurztext PSP Bezeichnung EmpfStelle TextKosten LstArt Leistungsart Stunden Kurztext2 Status
do

  [[ -z "$Datum" ]] && continue

  resolve_mapping "$PSP" "$Bezeichnung"

  if [[ -z "${PROJECT_ID:-}" ]]; then
    echo "SKIP: no mapping for PSP=$PSP name=$Bezeichnung"
    continue
  fi

  # =========================
  # convert hours -> HH:MM
  # =========================
  total_minutes=$(awk -v h="$Stunden" 'BEGIN {printf "%d", h*60}')
  hh=$((total_minutes / 60))
  mm=$((total_minutes % 60))
  DURATION=$(printf "%02d:%02d" "$hh" "$mm")

  # =========================
  # JSON payload
  # =========================
  JSON=$(cat <<EOF
{
  "user_id": $USER_ID,
  "status_id": $STATUS_ID,
  "client_service_id": $CLIENT_SERVICE_ID,
  "text": "$Kurztext2",
  "allowable_bill": true,
  "contact_id": $CONTACT_ID,
  "sub_contact_id": $SUB_CONTACT_ID,
  "pr_project_id": $PROJECT_ID,
  "pr_package_id": $PACKAGE_ID,
  "pr_milestone_id": null,
  "tracking": {
    "type": "duration",
    "date": "$Datum",
    "duration": "$DURATION"
  }
}
EOF
)

  echo "→ $Datum | $Kurztext2 | project=$PROJECT_ID package=$PACKAGE_ID duration=$DURATION"

  # =========================
  # DRY RUN MODE
  # =========================
  if [[ "$DRY_RUN" == true ]]; then
    echo "$JSON"
    continue
  fi

  # =========================
  # API CALL
  # =========================
  curl -s -X POST "https://api.bexio.com/2.0/timesheet" \
    -H "Accept: application/json" \
    -H "Authorization: Bearer $API_TOKEN" \
    -H "Content-Type: application/json" \
    -d "$JSON"

  echo ""

done

echo "DONE"

