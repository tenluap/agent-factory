# macOS signing and notarization in CI

## Inventory first

```bash
security find-identity -v -p codesigning | grep "Developer ID"   # Application cert
security find-identity -v | grep "Developer ID Installer"        # Installer cert (needed for the .pkg vpk builds)
```

- **Developer ID Installer missing** → create it (Account Holder role). Without Xcode GUI automation: generate the key + CSR locally, upload on developer.apple.com, download the `.cer` (browser-agent.md):
  ```bash
  openssl genrsa -out installer.key 2048
  openssl req -new -key installer.key -out installer.csr -subj "/emailAddress=<apple id>/CN=<App> Developer ID Installer/C=US"
  ```
  Portal: Certificates → + → **Developer ID Installer** → upload CSR → Download.
- Team ID is in the identity name `(...)`; the "Apple Development" cert's team can differ — use the Developer ID one.

## Build the two `.p12` files — legacy format, one password

OpenSSL 3/4 produce `.p12` that `security import` rejects with **"MAC verification failed during PKCS12 import (wrong password?)"** — locally and on the CI runner. Do everything in **one shell** so the password is generated once and only ever piped into `gh`:

```bash
set -e; W=$(mktemp -d); chmod 700 "$W"; PW=$(openssl rand -hex 24)
security export -t identities -f pkcs12 -P "$PW" -o "$W/build.p12" login.keychain-db   # Application identity (exports all identities)
openssl x509 -inform DER -in installer.cer -out "$W/inst.pem"
curl -s -o "$W/g2.cer" https://www.apple.com/certificateauthority/DeveloperIDG2CA.cer && openssl x509 -inform DER -in "$W/g2.cer" -out "$W/g2.pem"
openssl pkcs12 -export -legacy -inkey installer.key -in "$W/inst.pem" -certfile "$W/g2.pem" -passout pass:"$PW" -out "$W/installer.p12"
# validate exactly as CI imports
KC="$W/v.keychain-db"; security create-keychain -p x "$KC"; security unlock-keychain -p x "$KC"
security import "$W/build.p12" -P "$PW" -A -t cert -f pkcs12 -k "$KC"
security import "$W/installer.p12" -P "$PW" -A -t cert -f pkcs12 -k "$KC"
[ "$(security find-identity -v "$KC" | grep -c 'Developer ID')" -ge 2 ] || { echo VALIDATION FAILED; exit 1; }
security delete-keychain "$KC"
base64 < "$W/build.p12"     | gh secret set MAC_BUILD_CERT_P12_BASE64
base64 < "$W/installer.p12" | gh secret set MAC_INSTALLER_CERT_P12_BASE64
printf '%s' "$PW"           | gh secret set MAC_P12_PASSWORD
rm -rf "$W" installer.key
```

`security export` exports every identity in the keychain; to ship only Developer ID, export the single identity from Keychain Access (right-click → Export) instead.

## Other secrets

- `MAC_SIGN_APP_IDENTITY`, `MAC_SIGN_INSTALL_IDENTITY` — full identity strings.
- `MAC_KEYCHAIN_PASSWORD` — random (`openssl rand -hex 24`), only for the CI temp keychain.
- Notarization: `APPLE_ID`, `APPLE_APP_PASSWORD` (appleid.apple.com → App-Specific Passwords; the user sets it), `APPLE_TEAM_ID`. An App Store Connect API key (`notarytool --key/--key-id/--issuer`) is the alternative that survives password changes.

## Failure signs

- `MAC verification failed` → legacy `.p12` (above).
- Notarization Invalid → `xcrun notarytool log <id> --keychain-profile <profile>`; usual causes: unsigned nested dylibs, missing hardened runtime, signing after a later file change (harden *before* `vpk pack`).
