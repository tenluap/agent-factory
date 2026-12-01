#!/usr/bin/env bash
# Rotates the client secret of the "Oroma Store CI" Entra app that store.yml uses to submit to the Microsoft Store.
#
#   1. Creates a new 2-year secret (appended, so the old one keeps working until this script finishes).
#   2. Stores it as the GitHub secret PARTNER_CENTER_CLIENT_SECRET and records its expiry in the repository
#      variable STORE_SECRET_EXPIRES (read by .github/workflows/secret-expiry.yml).
#   3. Deletes the older secrets of the app.
#
# Needs: az (signed in to tenant 46fd720d-e2c3-4143-8f3a-380805671e4d as an owner of the app) and gh (signed in with
# admin rights on tenluap/Oroma_Studio). The new secret is never printed.
#
# Usage: scripts/release/rotate-store-secret.sh [--keep-old]
set -euo pipefail

APP_ID="1fb51490-2c07-4fff-952c-ea8ccaf2656f"
REPO="tenluap/Oroma_Studio"
KEEP_OLD=false
[[ "${1:-}" == "--keep-old" ]] && KEEP_OLD=true

command -v az >/dev/null || { echo "az CLI not found: https://learn.microsoft.com/cli/azure/install-azure-cli" >&2; exit 1; }
command -v gh >/dev/null || { echo "gh CLI not found: https://cli.github.com" >&2; exit 1; }
az account show -o none 2>/dev/null || { echo "Run 'az login' first (tenant 46fd720d-e2c3-4143-8f3a-380805671e4d)." >&2; exit 1; }
gh auth status >/dev/null 2>&1 || { echo "Run 'gh auth login' first." >&2; exit 1; }

OLD_KEYS=$(az ad app credential list --id "$APP_ID" --query "[].keyId" -o tsv)

NAME="github-store-ci-$(date -u +%Y%m%d)"
NEW_JSON=$(az ad app credential reset --id "$APP_ID" --append --display-name "$NAME" --years 2 -o json)
SECRET=$(printf '%s' "$NEW_JSON" | python3 -c 'import json,sys; print(json.load(sys.stdin)["password"])')
unset NEW_JSON
[[ -n "$SECRET" ]] || { echo "No secret returned by az; nothing changed in GitHub." >&2; exit 1; }

printf '%s' "$SECRET" | gh secret set PARTNER_CENTER_CLIENT_SECRET -R "$REPO"
unset SECRET
echo "Stored the new secret ($NAME) as PARTNER_CENTER_CLIENT_SECRET."

EXPIRES=$(az ad app credential list --id "$APP_ID" --query "[?displayName=='$NAME'].endDateTime | [0]" -o tsv)
gh variable set STORE_SECRET_EXPIRES -R "$REPO" --body "$EXPIRES"
echo "Recorded STORE_SECRET_EXPIRES=$EXPIRES."

if [[ "$KEEP_OLD" == false && -n "$OLD_KEYS" ]]; then
  for key in $OLD_KEYS; do
    az ad app credential delete --id "$APP_ID" --key-id "$key"
    echo "Deleted old secret $key."
  done
fi

echo "Done. Close the 'Store submission secret expires' issue if one is open."
