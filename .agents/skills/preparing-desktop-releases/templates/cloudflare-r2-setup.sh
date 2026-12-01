#!/usr/bin/env bash
# One-time setup of the Cloudflare R2 bucket that serves the Oroma self-update feed (ADR 0061).
#
# R2 holds only the newest release per channel (the release workflow uploads with --keepMaxReleases 1); the full
# archive of every version lives on GitHub Releases. The app reads the feed at https://updates.oromastudio.com.
#
# Prerequisites:
#   - Node.js (for `npx wrangler`), and a Cloudflare account that owns oromastudio.com on Cloudflare DNS.
#   - You log in in your own browser: this script runs `wrangler login` and you approve there.
#
# What this does NOT do (Cloudflare requires the dashboard for these — the script prints the exact steps):
#   - Create the R2 *S3 API token* the CI uses. Wrangler cannot mint S3 tokens.
#
# Usage: scripts/release/cloudflare-r2-setup.sh [bucket-name]
set -euo pipefail

BUCKET="${1:-oroma-updates}"
DOMAIN="updates.oromastudio.com"
WRANGLER=(npx --yes wrangler@latest)

echo "== Oroma update feed: Cloudflare R2 setup =="
echo "Bucket:  $BUCKET"
echo "Domain:  $DOMAIN"
echo

echo "1/3 Signing in to Cloudflare (your browser opens; approve there)…"
"${WRANGLER[@]}" login

echo "2/3 Creating the R2 bucket (ignored if it already exists)…"
"${WRANGLER[@]}" r2 bucket create "$BUCKET" || echo "  (bucket may already exist — continuing)"

echo "3/3 Attaching the custom domain $DOMAIN to the bucket…"
# Public read access over a custom domain. Cloudflare creates the CNAME on oromastudio.com's zone automatically.
"${WRANGLER[@]}" r2 bucket domain add "$BUCKET" --domain "$DOMAIN" --min-tls 1.2 || {
  echo "  Could not attach the domain from the CLI. Add it in the dashboard:"
  echo "    R2 > $BUCKET > Settings > Public access > Custom Domains > Connect Domain > $DOMAIN"
}

cat <<EOF

== Almost done — two manual steps in the Cloudflare dashboard ==

A) Create the S3 API token the release workflow uses (wrangler cannot):
   R2 > Overview > "Manage R2 API Tokens" > Create API Token
     - Permissions: Object Read & Write
     - Scope: this bucket ($BUCKET)
   Copy the Access Key ID, Secret Access Key, and the S3 endpoint
   (https://<ACCOUNT_ID>.r2.cloudflarestorage.com).

B) Add these repository secrets on github.com/tenluap/Oroma_Studio (Settings > Secrets and variables > Actions):
     R2_ENDPOINT            = https://<ACCOUNT_ID>.r2.cloudflarestorage.com
     R2_BUCKET              = $BUCKET
     R2_ACCESS_KEY_ID       = <the Access Key ID>
     R2_SECRET_ACCESS_KEY   = <the Secret Access Key>

   And, to sign releases so macOS/Windows don't block them:
     MAC_BUILD_CERT_P12_BASE64, MAC_INSTALLER_CERT_P12_BASE64, MAC_P12_PASSWORD, MAC_KEYCHAIN_PASSWORD,
     APPLE_ID, APPLE_APP_PASSWORD, APPLE_TEAM_ID, MAC_SIGN_APP_IDENTITY, MAC_SIGN_INSTALL_IDENTITY,
     WINDOWS_SIGN_TEMPLATE.

Then push a tag to release:   git tag v1.0.0 && git push origin v1.0.0
  (v1.0.0 -> stable, v1.0.0-beta.1 -> beta, v1.0.0-alpha.1 -> alpha)
EOF
