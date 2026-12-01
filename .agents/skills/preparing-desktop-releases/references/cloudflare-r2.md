# Update feed on Cloudflare R2

Reference script: `templates/cloudflare-r2-setup.sh`. Uses `npx wrangler@latest`.

## Steps

1. **Auth:** `npx wrangler whoami`. If it already shows an OAuth login, no browser login is needed.
2. **Pick the account that owns the DNS zone.** With several accounts wrangler refuses in non-interactive mode; set `CLOUDFLARE_ACCOUNT_ID`. A custom domain only attaches inside the account that owns the zone, and R2 must be enabled on that account (error `10042 Please enable R2` → dashboard step, needs a card).
3. **Find the zone id** (no wrangler command lists zones). Use the wrangler OAuth token, never print it:
   ```bash
   TOK=$(grep '^oauth_token' ~/Library/Preferences/.wrangler/config/default.toml | sed -E 's/^oauth_token *= *"([^"]+)".*/\1/')
   curl -s -H "Authorization: Bearer $TOK" "https://api.cloudflare.com/client/v4/zones?name=<domain>" \
     | python3 -c 'import sys,json;[print(z["id"],z["account"]["id"]) for z in json.load(sys.stdin)["result"]]'
   ```
   (Linux path: `~/.config/.wrangler/config/default.toml`.)
4. `CLOUDFLARE_ACCOUNT_ID=<acct> npx wrangler r2 bucket create <bucket>`
5. `npx wrangler r2 bucket domain add <bucket> --domain updates.<domain> --zone-id <zone> --min-tls 1.2 --force`
   `ownership_status`/`ssl_status: pending` is normal for a few minutes (`wrangler r2 bucket domain list <bucket>`).
6. **S3 API token: dashboard only** (wrangler and the OAuth token cannot mint it): R2 → Manage R2 API Tokens → Object Read & Write, scoped to the bucket. The user sets `R2_ACCESS_KEY_ID` / `R2_SECRET_ACCESS_KEY` with `gh secret set` themselves.
7. Set `R2_ENDPOINT=https://<acct>.r2.cloudflarestorage.com` and `R2_BUCKET` via `gh secret set`.
8. Optional: a Cache Rule bypassing `updates.<domain>/releases.*` so clients never see a stale feed after `--keepMaxReleases 1` deletes the old package.

## Verify

```bash
curl -sS -o /dev/null -w "http=%{http_code} ssl=%{ssl_verify_result}\n" https://updates.<domain>/
```
`http=404 ssl=0` before the first release is correct (TLS works, bucket empty).
