# Templates

A working reference from a shipped Avalonia app (Oroma Studio, Dec 2026): Velopack updater + prompt, release CI to
GitHub + Cloudflare R2, Developer ID signing, Microsoft Store MSIX auto-submission, secret-expiry warning.

Adapt, don't copy blindly. Replace every app-specific value:

| Value in templates | Meaning |
|---|---|
| `OromaStudio` (vpk `-u`), `OromaApp` / `OromaApp.exe` | Velopack package id, main executable |
| `tenluap/Oroma_Studio` | GitHub repo |
| `com.oromastudio.oroma` | macOS bundle id |
| `updates.oromastudio.com`, `oroma-updates` | feed domain, R2 bucket |
| `9N3Q7ZVL3LQZ` | Microsoft Store product id |
| `OromaStudio.OromaStudio`, `CN=35166900-…`, `Paul Ehigie` | Partner Center identity (store.parcel.json) |
| `1fb51490-…`, `46fd720d-…` | Entra app id, tenant id (rotate-store-secret.sh) |
| `src/Oroma.App`, `Oroma.App.store.parcel`, `src/Oroma.App/Assets/AppIcon` | project and asset paths |
| `ACCELERATE_LICENSE_KEY` | secret name holding the Parcel licence |
| `npx bla-agents harden` | hardening step (pin its version) |
| `AppInfo.UpdatesFeedUrl`, `AppSettings.*`, `Oroma.Render.Legal.AppInfo` | the app's own config/settings types |

Scripts are invoked through their interpreter: `pwsh velopack-release.ps1 …`, `bash rotate-store-secret.sh`.
