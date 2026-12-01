---
name: macos-package-notarization
description: Build, sign, notarize and staple macOS installers and distribution containers — .pkg installers, .dmg disk images and .zip archives that carry an app — for download outside the Mac App Store, and fix anything blocking it. Use for "notarize a pkg", "productbuild", "productsign", "Developer ID Installer", "notarize a dmg", "installer is not signed", "Apple could not verify", "notarytool rejected my package", or a missing installer certificate. Preflights, reads Apple's rejection log, explains each failure in depth and uses agent-browser to guide the user through the Apple Developer account. For a bare .app use macos-app-notarization first.
---

# macOS package notarization

Applies to the file the user actually ships: a `.pkg` installer, a `.dmg`, or a `.zip`. The app inside must already be signed, hardened and notarized: **notarize the app first** (`macos-app-notarization`), then wrap it.

## Which container, which certificate

| Container | Sign with | Notarize | Staple |
|---|---|---|---|
| `.app` in a `.zip` | app: Developer ID **Application** | the zip | the `.app` before zipping |
| `.dmg` | dmg: Developer ID **Application** (`codesign`) | the dmg | the dmg (and the app inside) |
| `.pkg` | pkg: Developer ID **Installer** (`productsign` / `productbuild --sign`); inside binaries: Application | the pkg | the pkg |

The installer certificate is a **different certificate** from the app one. `Developer ID Installer: Name (TEAMID)` does not appear under `find-identity -p codesigning`; list it with:

```bash
security find-identity -v | grep "Developer ID Installer"
```

Recommend the container to the user if they have not chosen: a `.dmg` with the app and an Applications link for a plain app, a `.pkg` when the product installs outside `/Applications` (command line tools, daemons, kernel-free helpers), runs scripts, or needs a licence screen.

## Rules

- Never ask for, read, print or store the Apple ID password, app-specific password or 2FA code. The user types them into their own terminal prompt or browser.
- Do not claim success without the real command output: the final `spctl` and `stapler validate` lines.
- Do not invent paths, identifiers or team ids. Read them from the project, `security` and `Info.plist`.

## Step 0. Preflight (run all)

```bash
security find-identity -v                                  # Application and Installer certificates
xcrun notarytool history --keychain-profile <profile>      # credentials profile works (empty history = fine)
xcrun stapler --help >/dev/null && echo stapler-ok
pkgutil --check-signature <file>.pkg                       # for an existing pkg
spctl -a -vv -t exec <App>.app                             # the inner app must already say Notarized Developer ID
```

Route problems:

| Finding | Go to |
|---|---|
| No `Developer ID Installer` identity (for a pkg) | Fix A |
| No `Developer ID Application` identity | `macos-app-notarization` Fix A |
| Profile missing, 401, or 403 | Fix B / Fix C below |
| Inner app not notarized | Do the app first (`macos-app-notarization`) |

## Step 1. The payload

- **pkg:** put the signed, notarized, stapled `.app` in a staging root. Any other Mach-O (helpers, daemons, CLI tools, dylibs) must be signed with Developer ID Application, `--options runtime`, `--timestamp`. Unsigned binaries in a pkg are rejected even though the pkg itself is signed.
- **dmg:** stage a folder with the stapled `.app` and a symlink: `ln -s /Applications staging/Applications`.

## Step 2. Build

### dmg

```bash
hdiutil create -volname "<Name>" -srcfolder staging -ov -format UDZO "<Name>.dmg"
codesign --force --sign "Developer ID Application: Name (TEAMID)" --timestamp "<Name>.dmg"
codesign --verify --verbose=2 "<Name>.dmg"
```

### pkg (component then product)

```bash
# 1. component package from the staging root
pkgbuild --root staging-root --identifier <bundle-id>.pkg --version <x.y.z> \
  --install-location /Applications "<Name>-component.pkg"
#    if the app is relocatable and the user moved it, pass a component plist: pkgbuild --analyze, set BundleIsRelocatable to false
# 2. product archive, signed with the Installer certificate
productbuild --package "<Name>-component.pkg" \
  --sign "Developer ID Installer: Name (TEAMID)" --timestamp "<Name>.pkg"
pkgutil --check-signature "<Name>.pkg"      # want: signed by a developer certificate issued by Apple, trusted, with timestamp
```

An existing unsigned pkg: `productsign --sign "Developer ID Installer: Name (TEAMID)" --timestamp in.pkg out.pkg`.

For install scripts (`pkgbuild --scripts <dir>`), make them executable, with a shebang. Scripts run as root: keep them minimal and tell the user what they do.

## Step 3. Notarize

```bash
xcrun notarytool submit "<Name>.pkg" --keychain-profile <profile> --wait     # or .dmg, or a .zip
```

`Accepted` → Step 4. `Invalid` → read the log:

```bash
xcrun notarytool log <submission-id> --keychain-profile <profile> log.json
```

Then match `issues[].message` to the table below. Fix the cause (usually inside the payload), rebuild, and resubmit. Resume interrupted waits with `xcrun notarytool history` and `info <id>` instead of resubmitting.

## Step 4. Staple and prove

```bash
xcrun stapler staple "<Name>.pkg"        # or .dmg
xcrun stapler validate "<Name>.pkg"
spctl -a -vv -t install "<Name>.pkg"     # pkg: want "accepted  source=Notarized Developer ID"
spctl -a -vv -t open --context context:primary-signature "<Name>.dmg"   # dmg
```

A `.zip` cannot be stapled; staple the `.app` inside **before** zipping and ship that zip. The notarization ticket stays online for the zip as well.

Test with a download through a browser (quarantine flag set), on a clean Mac if possible: the installer or the dmg-mounted app must open with no warning.

## Failure catalog

| Message | Cause | Fix |
|---|---|---|
| `The binary is not signed with a valid Developer ID certificate` (path inside the pkg) | A binary in the payload is unsigned or ad-hoc | Sign it with Developer ID Application, rebuild the pkg |
| `The signature does not include a secure timestamp` | Missing `--timestamp` (also on `productbuild`) | Re-sign with timestamp; needs network |
| `The executable does not have the hardened runtime enabled` | Missing `--options runtime` on a payload binary | Re-sign with it |
| `The package is not signed with a Developer ID Installer certificate` / `pkgutil` says "no signature" | Signed with the Application cert, or not signed | Use the **Installer** certificate with `productsign` or `productbuild --sign` |
| `The signature of the binary is invalid` | The payload changed after signing | Rebuild from clean; sign last |
| `The archive contains criteria that cannot be notarized` | Nested installer or app that is not itself signed, unsupported archive layout | Sign every nested pkg/app individually; flatten the layout |
| `The binary uses an SDK older than 10.9` | Old third-party binary | Update or replace it |
| `get-task-allow entitlement` | Debug entitlement | Remove from the entitlements |
| `stapler` Error 65 right after Accepted | Ticket not propagated yet | Wait one to two minutes, retry |
| `spctl`: `source=Unnotarized Developer ID` or rejected | File changed after notarization, or the wrong file was stapled | Staple the exact shipped file; never repack after |
| Installer shows "Apple could not verify … is free of malware" | Not notarized or not stapled | Complete Steps 3 and 4 |
| `hdiutil: create failed - Resource busy` | A stale mounted image | `hdiutil detach` the volume, retry |
| `No Keychain password item found for profile` / 401 / 403 | Credentials or agreement | Fix B / Fix C |

## Fixes that need the Apple account (use agent-browser)

All done in the user's own logged-in browser session. Say what you are opening and why. The user does the login and the 2FA code; you do the navigating.

### Setting up agent-browser

1. `which agent-browser`; if absent: `npm i -g agent-browser && agent-browser install`.
2. Load its own guide first: `agent-browser skills get core`.
3. Use a visible (headed) browser, keep the session so the user logs in once, and snapshot after every navigation before clicking. Never type credentials: wait while the user finishes the login.

### Fix A: Developer ID Installer certificate

Needs the Account Holder (or Admin).

1. Xcode → Settings → Accounts → team → **Manage Certificates…** → **+** → **Developer ID Installer**. Verify with `security find-identity -v | grep "Developer ID Installer"`.
2. Browser route: `https://developer.apple.com/account/resources/certificates/list` → **+** → **Developer ID Installer** → G2 Sub-CA → upload a CSR made on **this** Mac (Keychain Access → Certificate Assistant → Request a Certificate from a Certificate Authority → save to disk) → download the `.cer` → double-click it.
3. Shown as untrusted or missing its private key: the CSR was created on another Mac. Make a new CSR here. Install the **Developer ID – G2** intermediate from `https://www.apple.com/certificateauthority/` if the chain is untrusted.

### Fix B: credentials profile

1. `https://account.apple.com` → **Sign-In and Security** → **App-Specific Passwords** → **+** → name it `notarytool` → the user copies the password (agent stops here).
2. The user runs in their own terminal and pastes at the prompt:
   `xcrun notarytool store-credentials <profile> --apple-id <email> --team-id <TEAMID>`
3. Confirm with `xcrun notarytool history --keychain-profile <profile>`.
4. The Apple ID must belong to the developer team (`https://developer.apple.com/account` → Membership details shows the Team ID). Two-factor authentication must be on.

### Fix C: agreements and membership

1. `https://developer.apple.com/account`: a banner about an updated or unaccepted agreement causes HTTP 403 on notarization. Only the **Account Holder** can accept the Apple Developer Program License Agreement.
2. Membership details must read **Active**. A lapsed renewal blocks notarization.

## Finish

Report:

- what was built and inspected, with the submission id and the final `spctl` and `stapler validate` lines
- whether the installer is distribution-ready
- the top remaining risk (clean-Mac test not done, hosting for the download, uninstall story for a pkg, architecture coverage)
- the one next step

Offer to add the build, sign, notarize and staple steps to the project's release script with the identity and the keychain profile as environment variables, failing fast on any signing error, and never putting a secret in the script.
