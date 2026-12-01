---
name: preparing-desktop-releases
description: Use when preparing a .NET desktop app (Avalonia, WPF, WinForms) for public release or distribution - in-app self-update or auto-update prompts, stable/beta/alpha update channels, GitHub Releases or Cloudflare R2 update feeds, Velopack or vpk, macOS signing and notarization in CI, Microsoft Store MSIX submission from CI, Partner Center, app icons for desktop/iOS/Android, or when a release step fails ("MAC verification failed", notarization rejected, msstore 401, personal account cannot associate tenant).
---

# Preparing desktop releases

## Overview

A shippable .NET desktop release is five independent pieces: **in-app updater → release CI → update feed → platform signing/stores → icons**. Each has one or two non-obvious traps that silently ship a broken release. This skill is the proven order and the traps; the `templates/` folder holds a complete working implementation (Avalonia + Velopack + Cloudflare R2 + Developer ID + Microsoft Store) to adapt, not rewrite.

## Do this in order

| # | Phase | Done when | Read |
|---|---|---|---|
| 1 | In-app updater + prompt + track picker | Unit tests pass; updater is a no-op when not Velopack-installed | [references/updater.md](references/updater.md) |
| 2 | Release CI (tag → build → harden → pack → upload) | `-DryRun` plans one channel **per OS and arch** | [references/release-ci.md](references/release-ci.md) |
| 3 | Update feed (Cloudflare R2 + custom domain) | HTTPS answers on the domain (404 before first release is correct) | [references/cloudflare-r2.md](references/cloudflare-r2.md) |
| 4 | macOS signing + notarization secrets | Both `.p12` import into a **throwaway keychain** | [references/macos-signing.md](references/macos-signing.md) |
| 5 | Windows via Microsoft Store (no paid cert) | Client-credentials token reads the product from the Store API | [references/microsoft-store.md](references/microsoft-store.md) |
| 6 | Icons from one 1024 master | MSIX tile, `actool`, and APK all show the icon | [references/icons.md](references/icons.md) |
| 7 | Merge, tag `vX.Y.Z-beta.1`, watch the first run, then first manual Store submission | Feed JSON present per channel; app updates itself | release-ci.md |

Dashboards (Cloudflare, Apple Developer, Partner Center) are driven in the user's Chrome per [references/browser-agent.md](references/browser-agent.md).

## Rules that baseline agents get wrong

1. **One Velopack channel per OS *and* architecture**: `{os}-{arch}-{track}` (`osx-arm64-beta`). Two arches in one channel overwrite each other's package and `releases.{channel}.json`.
2. **`VelopackApp.Build().SetAutoApplyOnStartup(false).Run()`** first in `Main`, or downloaded updates install without the user choosing Install.
3. **Order: publish (loose files, no AOT/single-file/trim) → harden → `vpk pack`.** `vpk pack` signs and notarizes itself. Never let a packager rebuild over hardened output.
4. **GitHub Actions `if:` cannot see a step's own `env:` and cannot read `secrets`.** Lift the secret into job-level `env:` and test `env.X != ''`.
5. **OpenSSL 3+ `.p12` files fail `security import` with "MAC verification failed".** Export with `openssl pkcs12 -export -legacy`. If CI imports several `.p12` with one password variable, regenerate them together with one password.
6. **Cloudflare R2 custom domains attach only within the account that owns the DNS zone.** `wrangler` cannot mint S3 tokens (dashboard only) and `r2 bucket domain add` needs `--zone-id`.
7. **Microsoft Store**: first submission is manual; `msstore publish -i` takes `.msix`/`.msixupload` only (bundle arches with `makeappx`, zip the bundle to `.msixupload`); a personal Microsoft account is `#EXT#` in its own Azure directory and cannot associate the tenant — a native work account with Global Administrator must.
8. **Avalonia Parcel**: values set in the `.parcel` file beat `PARCEL_*` env vars; `.appxmanifest` templates were not picked up — use a separate store `.parcel` for the Store identity; `create-msix --runtime win-x64` or it uses the host arch.
9. **Secrets never appear in output.** Pipe straight into `gh secret set`; delete temp keys, profiles and cookies after.
10. **Ask before anything billable, outward or privileged**: creating cloud resources, admin accounts, publishing, pushing tags.

## Quick reference: secrets the templates expect

| Area | GitHub secrets / variables |
|---|---|
| Feed | `R2_ENDPOINT`, `R2_BUCKET`, `R2_ACCESS_KEY_ID`, `R2_SECRET_ACCESS_KEY` |
| macOS | `MAC_BUILD_CERT_P12_BASE64`, `MAC_INSTALLER_CERT_P12_BASE64`, `MAC_P12_PASSWORD`, `MAC_KEYCHAIN_PASSWORD`, `MAC_SIGN_APP_IDENTITY`, `MAC_SIGN_INSTALL_IDENTITY`, `APPLE_ID`, `APPLE_APP_PASSWORD`, `APPLE_TEAM_ID` |
| Store | `PARTNER_CENTER_TENANT_ID`, `_CLIENT_ID`, `_CLIENT_SECRET`, `_SELLER_ID`; var `STORE_SECRET_EXPIRES`; Parcel licence (`AVALONIA_TOOLS_LICENSE_KEY` ← any secret name) |
| Windows signing (optional, paid) | `AZURE_TENANT_ID`, `AZURE_CLIENT_ID`, `AZURE_CLIENT_SECRET`, `TRUSTED_SIGNING_ENDPOINT/ACCOUNT/PROFILE` |

## Templates

`templates/` is a working reference from a shipped app. **Replace before use:** package id `OromaStudio`, exe `OromaApp`, repo `tenluap/Oroma_Studio`, bundle id, feed URL, Store product id, Partner Center identity, Entra app id/tenant. Files: `UpdateService.cs`, `UpdateDialogViewModel.cs`, `velopack-release.ps1`, `ReleasePackaging.psm1` (+ Pester tests), `release.yml`, `store.yml`, `secret-expiry.yml`, `rotate-store-secret.sh`, `cloudflare-r2-setup.sh`, `setup-windows-signing.sh`, `store.parcel.json`.

## Common mistakes

| Mistake | Symptom | Fix |
|---|---|---|
| One channel per OS | Some users get the other arch | Rule 1 |
| Stable newer than latest beta | Beta users never see it | Check own track plus more-stable tracks, offer the newest (updater.md) |
| R2 keeps 1 release but deltas on | Delta base missing, updates fail | `--delta None` with `--keepMaxReleases 1` |
| Feed JSON cached on the custom domain | Clients fetch deleted packages | Cache rule: bypass `releases.*.json` |
| `npx bla-agents` unpinned in a signing job | Supply-chain risk | Pin the version |
| Store build still runs the updater | Certification failure | No-op when `!IsInstalled` |
