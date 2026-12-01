# Release CI (tag → build → harden → pack → upload)

Reference implementation: `templates/release.yml`, `templates/velopack-release.ps1`, `templates/ReleasePackaging.psm1` (+ `ReleasePackaging.Tests.ps1`).

## Tags

`v1.2.3` → stable, `v1.2.3-beta.N` → beta, `v1.2.3-alpha.N` → alpha. Pack version = tag without `v` (keep the prerelease suffix; semver orders `alpha.2 < beta.1 < 1.2.3`). Put this logic in pure, Pester-tested functions.

## Per OS runner (vpk must run on the target OS)

Matrix: `windows-latest`, `macos-latest`, `ubuntu-latest`; each builds **both** arches of its OS. For each RID:

1. `dotnet publish -r <rid> -c Release --self-contained -p:PublishSingleFile=false -p:PublishTrimmed=false -p:PublishReadyToRun=false -p:PublishAot=false -o <pub>` — loose IL so the hardener can work and cross-arch builds need no native toolchain.
2. Harden (e.g. `npx bla-agents@<pinned> harden <pub> --apply`). Smoke-launch the hardened build if you can.
3. `vpk pack -u <PackId> -v <ver> -p <pub> -o <rel>/<channel> -c <os>-<arch>-<track> -r <rid> --mainExe <exe> --icon <ico|icns|png> --delta None [mac: --bundleId <id> --signAppIdentity … --signInstallIdentity … --notaryProfile … --keychain …] [win: --signTemplate "<cmd> {{file}}"]`
4. `vpk upload github --repoUrl … --token $GITHUB_TOKEN -o <rel>/<channel> -c <channel> --merge --publish --tag <tag> [--pre]` — the archive keeps every version.
5. `vpk upload s3 --endpoint $R2_ENDPOINT --bucket $R2_BUCKET --keyId … --secret … --region auto -o <rel>/<channel> -c <channel> --keepMaxReleases 1` — **last**, so a failed run never points the live feed at missing assets. If R2 rejects checksums, add `--disableChecksumValidation`.

`--keepMaxReleases 1` requires `--delta None` (a delta needs the previous full package, which R2 no longer has).

- **Smoke-test the hardened build** where the runner can run it (host OS and arch): launch `<pub>/<exe> --version` (or a headless self-test flag) and require exit 0 — hardening can break reflection, compiled XAML and JSON. Pin the hardener's version.
- **Linux**: vpk produces an AppImage; no signing step. Cross-packing `linux-arm64` on an x64 runner was not verified — if vpk refuses, add an `ubuntu-24.04-arm` runner for that RID.
- **Private repo**: the job's `GITHUB_TOKEN` with `contents: write` is enough for `vpk upload github`. Clients must never read from GitHub (private assets need a token) — the app reads only the R2 domain.

## Workflow details that bite

- `permissions: contents: write` for the release upload.
- **A step's own `env:` and `secrets.*` are not visible to its `if:`.** Put `X: ${{ secrets.X }}` in job `env:`, then `if: env.X != ''`.
- Windows-only steps that build a signing command can export it with `"NAME=value" >> $GITHUB_ENV`; do **not** also set `NAME` in the later step's `env:` (step env overrides `GITHUB_ENV`, an empty secret would blank it).
- macOS keychain step: create a temp keychain, import both `.p12`, `xcrun notarytool store-credentials <profile> --apple-id … --team-id … --password … --keychain <kc>`, export `MAC_KEYCHAIN`/`MAC_NOTARY_PROFILE` to `GITHUB_ENV`, delete the keychain in an `always()` step.
- Velopack supplies default hardened-runtime entitlements suitable for .NET; pass `--signEntitlements` only for extra needs. App Sandbox is not supported.
- Unsigned Windows direct downloads work but SmartScreen warns; trusted Windows distribution = Microsoft Store (microsoft-store.md).

## Verify before tagging

- `pwsh velopack-release.ps1 -Platform mac -Tag v1.2.3-beta.4 -DryRun` lists `osx-x64-beta` and `osx-arm64-beta` separately.
- Pester tests for tag → track/version/channel; YAML parses (`ruby -ryaml -e 'YAML.load_file(...)'`).
- First real run: tag a `-beta.1`; confirm `releases.<os>-<arch>-beta.json` per arch on the feed domain and an installed copy updates.
