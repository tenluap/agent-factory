---
name: macos-app-notarization
description: Sign, notarize and staple a macOS .app bundle for distribution outside the Mac App Store, and fix anything that blocks it. Use for "notarize my app", "Developer ID", "codesign", "hardened runtime", "notarytool", "Gatekeeper says damaged / unidentified developer", "stapler", an Invalid or Rejected notarization, or a missing certificate, agreement or app-specific password. Runs preflight checks, reads Apple's rejection log, explains each failure in depth with the exact fix, and uses agent-browser to walk the user through the Apple Developer account pages. For .pkg or .dmg installers use macos-package-notarization.
---

# macOS app notarization

Goal: a `.app` that opens on any Mac without a Gatekeeper warning. Apple needs three things: a **Developer ID Application** signature with the **hardened runtime** and a secure timestamp, a **notarization ticket** from Apple, and the ticket **stapled** to the app.

Work in this order. Stop at the first failing step, explain it, fix it, then continue. Never skip ahead.

## Rules

- Never ask for, read, print or store the user's Apple ID password, app-specific password or 2FA code in chat. The user types them into their own terminal prompt or browser. `notarytool store-credentials` without `--password` prompts safely.
- Do not claim success from a command you did not run. Quote the final `spctl` and `stapler validate` output.
- Notarization is not needed for local debug runs. Say so if the user only wants to run the app on their own Mac.
- Local detail (paths, ids, team) comes from the project, never invented. Ask only for what you cannot read.

## Step 0. Find the artifact and the build script

1. Look for an existing packaging script first (`grep -rln "codesign\|notarytool" scripts .github 2>/dev/null`). Extend it rather than writing a parallel one.
2. Find the `.app` (or the publish folder it is built from). If there is none, say you are inferring from project settings.

## Step 1. Preflight (read-only, run all of these)

```bash
security find-identity -v -p codesigning        # need a "Developer ID Application: Name (TEAMID)" line
xcrun notarytool --version                       # Xcode 13+ required
xcrun notarytool history --keychain-profile <profile>   # proves the credentials profile works
plutil -p <App>.app/Contents/Info.plist          # CFBundleIdentifier, CFBundleExecutable, versions
```

Decide from the output:

| Finding | Meaning | Go to |
|---|---|---|
| No `Developer ID Application` identity | Cannot sign for distribution. `Apple Development` and `Apple Distribution` do not notarize. | Fix A |
| `notarytool history` says "No Keychain password item found" | No saved credentials profile (or the keychain was locked or cleaned) | Fix B |
| `history` returns 401 / "Invalid credentials" | Wrong Apple ID, team or app-specific password | Fix B |
| `history` returns 403 / "required agreement" | A Developer Program agreement is unaccepted | Fix C |
| All good | Continue | Step 2 |

## Step 2. Check the bundle before signing

```bash
BIN="<App>.app/Contents/MacOS"
ls "$BIN"                                        # the CFBundleExecutable file must exist with exactly that name
file "$BIN"/* | grep -c Mach-O
```

Pitfalls found in real builds (check each):

1. **Executable name collision.** The default macOS volume ignores case. A bundle executable `Oroma` silently overwrites a CLI called `oroma` in the same folder. Keep the two names different and make `CFBundleExecutable` match a file that really is the app.
2. **Every file under `Contents/MacOS` is treated as code.** `codesign` of the bundle fails with `code object is not signed at all / In subcomponent: <file>` for any unsigned file there (managed `.dll`, `.json`, `.pdb`). Either sign each file or, for pure data (scripts, fixtures, images, JSON), move it to `Contents/Resources` and leave a symlink back if the app expects the old path.
3. **`CFBundleIdentifier` must be real reverse-DNS** (not `local.*`).
4. **Architectures.** For a cross build (arm64 host, x64 target) confirm native libraries are for the target (`lipo -info` / `file`). A reference project built without the target RID can pull the host's binaries.
5. **No `get-task-allow` entitlement** (debug builds add it; Apple rejects it).

## Step 3. Sign inside-out, never `--deep`

Order: every nested Mach-O and managed file first, then the bundle last.

```bash
ID="Developer ID Application: Name (TEAMID)"
# each nested file; an explicit identifier stops codesign taking the bundle's Info.plist id (verify error "invalid Info.plist")
codesign --force --sign "$ID" --options runtime --timestamp \
  --entitlements app.entitlements --identifier "<bundle-id>.<filename>" "<nested file>"
# then the bundle (covers the main executable)
codesign --force --sign "$ID" --options runtime --timestamp --entitlements app.entitlements "<App>.app"
codesign --verify --strict --verbose=2 "<App>.app"
```

Entitlements: add only what the app needs. For .NET: `com.apple.security.cs.allow-jit` and `com.apple.security.cs.allow-unsigned-executable-memory`. Add `com.apple.security.cs.disable-library-validation` only if the app loads libraries signed by someone else (plugins, user-supplied LGPL libraries). Explain each one you add and why.

Verify the signature: `codesign -dvv <App>.app` must show `flags=…(runtime)`, `Authority=Developer ID Application`, a `Timestamp`, and your `TeamIdentifier`.

## Step 4. Notarize

```bash
ditto -c -k --keepParent "<App>.app" "<App>.zip"
xcrun notarytool submit "<App>.zip" --keychain-profile <profile> --wait
```

- `status: Accepted` → Step 5.
- `status: Invalid` → get the log, then use the failure table below:
  `xcrun notarytool log <submission-id> --keychain-profile <profile> log.json` and read `issues[]` (each has `path`, `message`).
- Uploads can take a few minutes; Apple queue time is normal. Use `xcrun notarytool history` to resume after an interruption instead of resubmitting.

## Step 5. Staple, validate, prove

```bash
xcrun stapler staple "<App>.app"
xcrun stapler validate "<App>.app"
spctl -a -vv -t exec "<App>.app"        # want: accepted, source=Notarized Developer ID
ditto -c -k --keepParent "<App>.app" "<App>.zip"   # re-zip AFTER stapling for distribution
```

Finish with a launch test of the real bundle (`open -n <App>.app`), not the inner binary, and a clean-Mac test when possible (a Mac that has never run the app, download it through a browser so it gets the quarantine flag).

## Failure catalog (what it means, what to do)

| Message (log or tool) | Cause | Fix |
|---|---|---|
| `The binary is not signed with a valid Developer ID certificate` | Signed ad-hoc (`-`) or with Apple Development/Distribution | Sign with the Developer ID Application identity (Fix A if missing) |
| `The signature does not include a secure timestamp` | Missing `--timestamp` | Re-sign with `--timestamp` (needs network) |
| `The executable does not have the hardened runtime enabled` | Missing `--options runtime` | Re-sign with `--options runtime` |
| `The signature of the binary is invalid` | Modified after signing, or signed before a later file changed | Rebuild from clean, sign everything last, do not edit the bundle afterwards |
| `The binary uses an SDK older than 10.9` | Old native library built with an ancient SDK | Update or rebuild that library; if third-party, replace it |
| `The executable requests the com.apple.security.get-task-allow entitlement` | Debug entitlement | Remove it from the entitlements file |
| `The archive contains criteria that cannot be notarized` | Zip layout (a `.app` inside a folder with loose files), symlinks that leave the bundle | Zip with `ditto -c -k --keepParent`; keep symlinks inside the bundle |
| `invalid Info.plist (plist or signature have been modified)` on verify | A nested binary signed with the bundle's identifier, or the main executable not re-sealed | Give nested files their own `--identifier`; check `CFBundleExecutable` names the real main binary |
| `code object is not signed at all` | Unsigned file under `Contents/MacOS` | Sign it, or move data to `Contents/Resources` |
| `No Keychain password item found for profile` | Credentials profile missing | Fix B |
| `HTTP 401 / Invalid credentials` | Wrong Apple ID, Team ID or password | Fix B (new app-specific password) |
| `HTTP 403 … agreement` | Unaccepted agreement | Fix C |
| `stapler` Error 65 right after acceptance | Ticket not propagated yet | Wait one to two minutes and retry |
| `stapler` Error 73 / `spctl: rejected, source=Unnotarized Developer ID` | Wrong file stapled, or app changed after stapling | Staple the exact `.app` you ship; re-zip after |
| App "is damaged" on another Mac | Unsigned, unnotarized or quarantined re-zip done with the wrong tool | Re-zip with `ditto`, notarize and staple |

## Fixes that need the Apple account (use agent-browser)

Everything below is done in the user's own logged-in browser session. Tell the user what you are about to open and why, and hand over for the login and the 2FA code.

### Setting up agent-browser

1. `which agent-browser`. If missing: `npm i -g agent-browser && agent-browser install`.
2. Load its own guide before any command: `agent-browser skills get core`.
3. Open a **visible** browser window so the user can log in (headed mode, as the guide describes) and keep the session so the user logs in once.
4. After the user is logged in, take a snapshot of the page, find the element by its accessible name and act on it. Take a snapshot again after every navigation. Never type credentials; wait for the user to finish the login and the 2FA code, then continue.

### Fix A: create the Developer ID Application certificate

Needs the **Account Holder** role (or Admin, for Developer ID).

1. Easiest: Xcode → Settings → Accounts → select the team → **Manage Certificates…** → **+** → **Developer ID Application**. Verify with `security find-identity -v -p codesigning`.
2. Browser route, when Xcode cannot: open `https://developer.apple.com/account/resources/certificates/list`, click **+**, choose **Developer ID Application**, pick **G2 Sub-CA**, upload a certificate signing request, download the `.cer` and double-click it to install. Make a CSR in Keychain Access → Certificate Assistant → Request a Certificate from a Certificate Authority → save to disk.
3. If `find-identity` shows the certificate as `CSSMERR_TP_NOT_TRUSTED` or the identity is missing: the private key is not in the keychain (the CSR was made on another Mac). Create a new one on this Mac. Also install the **Developer ID – G2** intermediate from `https://www.apple.com/certificateauthority/` if the chain is untrusted.
4. Not shown at all after install: check you are looking in the **login** keychain, and that the certificate has not expired.

### Fix B: credentials profile (app-specific password)

1. The user opens `https://account.apple.com` → **Sign-In and Security** → **App-Specific Passwords** → **+** → name it `notarytool` → copy the generated password. (Agent: open the page, let the user log in, click through to App-Specific Passwords, stop before copying.)
2. The user runs this in their own terminal and pastes the password at the prompt:
   `xcrun notarytool store-credentials <profile> --apple-id <email> --team-id <TEAMID>`
3. Confirm: `xcrun notarytool history --keychain-profile <profile>` (an empty history is success).
4. The Apple ID must be the one that belongs to the developer team. Team ID: `https://developer.apple.com/account` → **Membership details**.
5. Two-factor authentication must be on for the Apple ID, or App-Specific Passwords is not offered.
6. If the profile vanishes later, the keychain was locked, replaced or cleaned. Re-run store-credentials.

### Fix C: accept the agreements, check membership

1. Open `https://developer.apple.com/account`. A red or yellow banner reading "agreement … updated" or "must accept" blocks notarization with HTTP 403. Only the **Account Holder** can accept the Apple Developer Program License Agreement. Click through, read, accept.
2. In Membership details confirm status **Active**. An expired membership (renewal lapsed) blocks notarization and Developer ID.
3. An organization account may need the Account Holder to accept on their login rather than yours.

## Finish

Report in this shape:

- what was inspected and run, with the submission id and final `spctl` line
- whether the app is distribution-ready
- the top remaining risk (for example: not yet tested on a clean Mac, hosting of legal links, unsupported architecture)
- the one next step

Offer a reusable script change (environment-variable driven identity and profile, fail-fast on signing errors, notarize and staple at the end) when the project's packaging script lacks it. Keep the secrets out of the script: only the identity name and the keychain profile name.
