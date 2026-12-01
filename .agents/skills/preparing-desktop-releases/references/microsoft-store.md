# Windows via the Microsoft Store (free trust, auto-submission)

Reference: `templates/store.yml`, `templates/store.parcel.json`, `templates/secret-expiry.yml`, `templates/rotate-store-secret.sh`.

Paid alternative for direct downloads: Azure Artifact Signing (~$10/mo, **paid** subscription — trial subs return 403; check `az rest --method get --url "https://management.azure.com/subscriptions?api-version=2022-12-01" --query "value[].subscriptionPolicies"` for `quotaId`/`spendingLimit`). Wizard: `templates/setup-windows-signing.sh`.

## 1. Identity

User registers (individual = free) at storedeveloper.microsoft.com, reserves the name, and reads **Product management → Product identity**: `Package/Identity/Name`, `Package/Identity/Publisher` (`CN=…`), `Package/Properties/PublisherDisplayName`. Public values — commit them. The **Store ID** (`9N…`) is on the same page.

## 2. MSIX with Avalonia Parcel

- `parcel` = NuGet tool `AvaloniaUI.Parcel`; pin as a local tool. Needs a licence: env `AVALONIA_TOOLS_LICENSE_KEY` (map from whatever secret name the user keeps it under).
- **`PARCEL_*` env vars apply only when the `.parcel` file does not set that key.** So a file's `PublishAot: True` wins (cross-OS AOT then fails: "Cross-OS native compilation is not supported").
- `.appxmanifest` templates were **not** detected (csproj dir, repo root, publish dir, `<AppxManifest>` item all tried). Use a **separate store `.parcel`**: copy the main one, set `GeneralSettings.PackageName` = identity Name, `GeneralSettings.Company` = PublisherDisplayName, `Win32Settings.MsixPublisher` = Publisher, `Win32Settings.SignInstaller` = `False` (the Store signs). Keeps macOS/Linux package names unchanged.
- Build with steps so the hardened files are what ships:
  `dotnet publish` (loose) → harden → `parcel step create-msix <pub> out.msix -p store.parcel --runtime win-x64 -w`
  Without `--runtime` the package gets the **host** arch. Version: `PARCEL_GENERAL_VERSION=X.Y.Z` (works when the file has no Version) → `X.Y.Z.0`.
- Verify: `unzip -p out.msix AppxManifest.xml | grep -oE '<Identity[^>]*>|<PublisherDisplayName>[^<]*'` must equal Partner Center exactly.
- Stable tags only (`if: !contains(github.ref_name, '-')`); the Store needs strictly increasing `X.Y.Z.0`.

## 3. Auto-submission

- Entra app for CI: `az ad app create --display-name "<App> Store CI" --sign-in-audience AzureADMyOrg`, `az ad sp create --id <appId>`, `az ad app credential reset --id <appId> --years 2` → pipe password into `gh secret set PARTNER_CENTER_CLIENT_SECRET`; also `_TENANT_ID`, `_CLIENT_ID`, `_SELLER_ID` (Partner Center → Account settings → Legal info → Developer → Publisher IDs).
- **Tenant association:** Partner Center → Account settings → **Tenants → Associate Microsoft Entra ID**. A personal account (gmail/outlook) is `#EXT#` in a directory it created (`az ad signed-in-user show` UPN contains `#EXT#`) and Microsoft rejects it ("can't sign in here with a personal account"). The user creates a **native work account** `name@<tenant>.onmicrosoft.com` with **Global Administrator** and signs in with it (MFA setup follows). Ask before creating admin accounts.
- Then **User management** needs "Sign in with Microsoft Entra ID" (the work account) → **Microsoft Entra applications → Add** → pick the app → **Manager** (Developer comes with it).
- Full YAML: `templates/store.yml` (job `msix`: matrix x64/arm64 on `windows-latest`, upload-artifact `store-msix-<arch>`; job `submit`: `needs: msix`, download-artifact `pattern: store-msix-*`, `merge-multiple: true`). `makeappx.exe` ships with the Windows SDK on `windows-latest`: `Get-ChildItem "${env:ProgramFiles(x86)}\Windows Kits\10\bin\*\x64\makeappx.exe" | Sort-Object FullName -Descending | Select-Object -First 1`.
- CI job: download both arch MSIX → `makeappx bundle /d <dir> /p app.msixbundle /bv X.Y.Z.0 /o` (Windows SDK) → zip the bundle → rename `.msixupload` → `uses: microsoft/microsoft-store-apppublisher@v1.1` → `msstore reconfigure --tenantId … --sellerId … --clientId … --clientSecret …` → `msstore publish <dir> -i <file>.msixupload -id <StoreId>`. Gate the job on `env.PARTNER_CENTER_SELLER_ID != ''` (job-level env).
- **First submission is manual** (listing, screenshots, age rating, privacy URL, runFullTrust justification); until then `publish` fails — expected.

## 4. Verify credentials without exposing the CI secret

Append a temporary 1-day secret, request a token, read the product, delete the temp secret:
```bash
az ad app credential reset --id <appId> --append --display-name verify --end-date <+1d>   # capture password, never echo
curl -s -X POST https://login.microsoftonline.com/<tenant>/oauth2/v2.0/token -d client_id=<appId> -d client_secret=<tmp> \
  -d scope=https://manage.devcenter.microsoft.com/.default -d grant_type=client_credentials        # → access_token
curl -s -H "Authorization: Bearer <tok>" https://manage.devcenter.microsoft.com/v1.0/my/applications/<StoreId>   # 200 + identity
az ad app credential delete --id <appId> --key-id <tmpKeyId>
```

## 5. Secret expiry

`msstore` accepts only a client secret or certificate (no federated OIDC), and auto-rotation would need another expiring token. So: repo variable `STORE_SECRET_EXPIRES` (from `az ad app credential list … endDateTime`), monthly `secret-expiry.yml` opens an issue 30 days ahead, `rotate-store-secret.sh` appends a new secret, sets it, updates the variable, deletes old ones. `workflow_dispatch` only works once the workflow is on the default branch.
