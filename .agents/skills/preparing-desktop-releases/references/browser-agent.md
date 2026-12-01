# Driving dashboards in the user's Chrome

For Cloudflare, Apple Developer and Partner Center steps. Tool: `agent-browser` (load its skill first). Argent cannot do this: it drives iOS/Android/Chromium apps it starts, has no general browser target, and cannot inject into hardened-runtime apps like Xcode.

## Setup (Chrome 136+ blocks `--remote-debugging-port` on the default profile — the flag is silently ignored)

Copy only the session data into a private debug profile, so the user's real Chrome is untouched:

```bash
W="$HOME/.release-agent-tmp"; SRC="$HOME/Library/Application Support/Google/Chrome"; DST="$W/chrome-profile"
rm -rf "$W"; mkdir -p "$DST/Default/Network"; chmod 700 "$W"
cp "$SRC/Local State" "$DST/"; cp "$SRC/Default/Network/Cookies" "$DST/Default/Network/"; cp "$SRC/Default/Preferences" "$DST/Default/"
"/Applications/Google Chrome.app/Contents/MacOS/Google Chrome" --user-data-dir="$DST" --remote-debugging-port=9222 \
  --no-first-run --no-default-browser-check --no-startup-window >/dev/null 2>&1 &
curl -s http://127.0.0.1:9222/json/version     # must answer
agent-browser --session <name> connect 9222
```

Verified on Chrome 158 (macOS, Dec 2026): the copied `Local State` + cookie DB open fine (same login Keychain decrypts them), but sign-in sessions for Apple (`idmsa.apple.com`) and Microsoft did **not** carry over: the **user signs in and does 2FA** in that window. The agent never types passwords and never reads secrets off the screen.

## Driving patterns

- Snapshot (`snapshot -i -c`), act on refs, re-snapshot after navigation; Apple and Microsoft sign-in live in iframes and refs go stale fast.
- "Element is covered by …header" on Partner Center: `focus @ref` then `press Enter`. Its buttons live in web components, so `eval` + `querySelector` cannot find them.
- File upload (CSR): `agent-browser upload @ref <path>`. Downloads land in `~/Downloads`; find with `find ~/Downloads -name '*.cer' -mmin -3`.
- If a step returns to `about:blank` or the same sign-in page, check what the page says (`read`) before retrying — e.g. "You can't sign in here with a personal account" means the account type is wrong, not that the user failed.
- Make sure the user acts in the **automated** window, not their normal Chrome.

## Cleanup (always)

```bash
agent-browser --session <name> close
pkill -f "user-data-dir=$HOME/.release-agent-tmp/chrome-profile"
rm -rf "$HOME/.release-agent-tmp"        # copied cookies, CSR keys, temp p12
```
