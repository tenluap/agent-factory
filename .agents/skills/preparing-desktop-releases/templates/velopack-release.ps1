<#
.SYNOPSIS
    Build, BLA-harden, sign and publish a self-updating Oroma release for one platform and one track (ADR 0061).

.DESCRIPTION
    For the given platform this script publishes BOTH CPU architectures, hardens each with bla-agents, packs each with
    Velopack (vpk) into its OWN channel ({rid}-{track}, e.g. osx-arm64-beta: Velopack needs one channel per OS and
    architecture, or the two overwrite each other), then uploads each channel to two places:

      - GitHub Releases (the durable archive: every version is kept), and
      - a Cloudflare R2 bucket (the live feed the app reads: --keepMaxReleases 1 keeps only the newest release per
        channel, so R2 holds one stable, one beta and one alpha per OS and architecture at a time).

    vpk must run on the target OS, so the CI matrix runs this on windows-latest, macos-latest and ubuntu-latest, each
    for its own platform. Deltas are disabled (--delta None): R2 keeps only the latest, so a delta base would be gone.

.PARAMETER Platform
    'win', 'mac' or 'linux'.

.PARAMETER Tag
    The release tag, e.g. 'v1.2.3', 'v1.2.3-beta.4' or 'v1.2.3-alpha.1'. The track and version are read from it.

.PARAMETER DryRun
    Print the planned commands and exit without publishing, hardening, packing or uploading.

.NOTES
    Required environment variables for a real run:
      GITHUB_TOKEN                      - uploads to GitHub Releases on tenluap/Oroma_Studio.
      R2_ENDPOINT                       - https://<account>.r2.cloudflarestorage.com
      R2_BUCKET                         - the R2 bucket name (e.g. oroma-updates).
      R2_ACCESS_KEY_ID, R2_SECRET_ACCESS_KEY - the R2 API token's S3 credentials.
    macOS signing (recommended, else Gatekeeper blocks the update):
      MAC_SIGN_APP_IDENTITY             - "Developer ID Application: Paul Ehigie (ANC89826ST)"
      MAC_SIGN_INSTALL_IDENTITY         - "Developer ID Installer: Paul Ehigie (ANC89826ST)"
      MAC_NOTARY_PROFILE, MAC_KEYCHAIN  - a notarytool profile name and the keychain the CI step created.
    Windows signing (recommended, else SmartScreen warns):
      WINDOWS_SIGN_TEMPLATE             - a full signtool/AzureSignTool template ending in {{file}}, or
      WINDOWS_SIGN_PARAMS               - signtool parameters (minus 'sign').
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory)][ValidateSet('win', 'mac', 'linux')][string]$Platform,
    [Parameter(Mandatory)][string]$Tag,
    [switch]$DryRun
)

$ErrorActionPreference = 'Stop'
Import-Module (Join-Path $PSScriptRoot 'ReleasePackaging.psm1') -Force

$repoRoot = (Resolve-Path (Join-Path $PSScriptRoot '../..')).Path
$appProject = Join-Path $repoRoot 'src/Oroma.App'
$track = Resolve-TrackFromTag -Tag $Tag
$version = Get-PackVersionFromTag -Tag $Tag
$rids = Get-VelopackRidsForPlatform -Platform $Platform
$packId = 'OromaStudio'
$mainExe = if ($Platform -eq 'win') { 'OromaApp.exe' } else { 'OromaApp' }
# Installer/bundle icon, exported from the Oroma design's store/desktop/icon (src/Oroma.App/Assets/AppIcon).
$iconDir = Join-Path $repoRoot 'src/Oroma.App/Assets/AppIcon'
$icon = switch ($Platform) {
    'win' { Join-Path $iconDir 'app.ico' }
    'mac' { Join-Path $iconDir 'app.icns' }
    'linux' { Join-Path $iconDir 'icon-1024.png' }
}
# macOS: keep the same bundle id the Parcel builds use, so permissions and settings carry over between install types.
$platformArgs = if ($Platform -eq 'mac') { @('--bundleId', 'com.oromastudio.oroma') } else { @() }
$repoUrl = 'https://github.com/tenluap/Oroma_Studio'
$pre = $track -ne 'stable'

# vpk's macOS/Windows signing flags, assembled from the environment. Empty on an unsigned run (a warning is printed).
function Get-SignArgs {
    $args = @()
    if ($Platform -eq 'mac') {
        if ($env:MAC_SIGN_APP_IDENTITY) { $args += @('--signAppIdentity', $env:MAC_SIGN_APP_IDENTITY) }
        if ($env:MAC_SIGN_INSTALL_IDENTITY) { $args += @('--signInstallIdentity', $env:MAC_SIGN_INSTALL_IDENTITY) }
        if ($env:MAC_NOTARY_PROFILE) { $args += @('--notaryProfile', $env:MAC_NOTARY_PROFILE) }
        if ($env:MAC_KEYCHAIN) { $args += @('--keychain', $env:MAC_KEYCHAIN) }
        if (-not $env:MAC_SIGN_APP_IDENTITY) { Write-Warning 'macOS build is NOT signed or notarized. Gatekeeper will block the downloaded update until MAC_SIGN_* are set.' }
    } elseif ($Platform -eq 'win') {
        if ($env:WINDOWS_SIGN_TEMPLATE) { $args += @('--signTemplate', $env:WINDOWS_SIGN_TEMPLATE) }
        elseif ($env:WINDOWS_SIGN_PARAMS) { $args += @('--signParams', $env:WINDOWS_SIGN_PARAMS) }
        else { Write-Warning 'Windows build is NOT Authenticode-signed. SmartScreen will warn until WINDOWS_SIGN_TEMPLATE or WINDOWS_SIGN_PARAMS is set.' }
    }
    $args
}

$signArgs = Get-SignArgs
$plan = [System.Collections.Generic.List[string]]::new()
$jobs = foreach ($rid in $rids) {
    $channel = Get-UpdateChannel -Rid $rid -Track $track
    [pscustomobject]@{
        Rid         = $rid
        Channel     = $channel
        PublishDir  = Join-Path $repoRoot "artifacts/velopack/publish/$rid"
        ReleasesDir = Join-Path $repoRoot "artifacts/velopack/$channel"
    }
}

foreach ($j in $jobs) {
    # Loose, self-contained files (no single-file, no trim, no AOT) so bla-agents can harden every assembly and vpk can pack them.
    $plan.Add("dotnet publish `"$appProject`" -r $($j.Rid) -c Release --self-contained -p:PublishSingleFile=false -p:PublishTrimmed=false -p:PublishReadyToRun=false -p:PublishAot=false -o `"$($j.PublishDir)`"")
    $plan.Add("npx bla-agents harden `"$($j.PublishDir)`" --apply")
    $plan.Add("dotnet vpk pack -u $packId -v $version -p `"$($j.PublishDir)`" -o `"$($j.ReleasesDir)`" -c $($j.Channel) -r $($j.Rid) --packTitle `"Oroma Studio`" --packAuthors `"Oroma Studio`" --mainExe $mainExe --icon `"$icon`" --delta None $($platformArgs -join ' ') $($signArgs -join ' ')")
    $plan.Add("dotnet vpk upload github --repoUrl $repoUrl --token `$GITHUB_TOKEN -o `"$($j.ReleasesDir)`" -c $($j.Channel) --merge --publish --releaseName `"Oroma $version`" --tag $Tag$(if ($pre) { ' --pre' })")
    $plan.Add("dotnet vpk upload s3 --endpoint `$R2_ENDPOINT --bucket `$R2_BUCKET --keyId `$R2_ACCESS_KEY_ID --secret `$R2_SECRET_ACCESS_KEY --region auto -o `"$($j.ReleasesDir)`" -c $($j.Channel) --keepMaxReleases 1")
}

if ($DryRun) {
    Write-Host "Planned Velopack release for platform '$Platform', track '$track', version '$version', channels $(($jobs.Channel) -join ', '):"
    $plan | ForEach-Object { Write-Host "  $_" }
    exit 0
}

& dotnet tool restore
if ($LASTEXITCODE -ne 0) { throw "[tool-restore] failed: dotnet exited $LASTEXITCODE" }

foreach ($j in $jobs) {
    foreach ($dir in @($j.PublishDir, $j.ReleasesDir)) { if (Test-Path $dir) { Remove-Item -Recurse -Force $dir } }
    New-Item -ItemType Directory -Force -Path $j.ReleasesDir | Out-Null

    & dotnet publish $appProject -r $j.Rid -c Release --self-contained -p:PublishSingleFile=false -p:PublishTrimmed=false -p:PublishReadyToRun=false -p:PublishAot=false -o $j.PublishDir
    if ($LASTEXITCODE -ne 0) { throw "[publish:$($j.Rid)] failed: dotnet exited $LASTEXITCODE" }

    # IL hardening before packing: vpk packs (and signs) the hardened files and never rebuilds over them.
    & npx bla-agents harden $j.PublishDir --apply
    if ($LASTEXITCODE -ne 0) { throw "[harden:$($j.Rid)] failed: bla-agents exited $LASTEXITCODE" }

    & dotnet vpk pack -u $packId -v $version -p $j.PublishDir -o $j.ReleasesDir -c $j.Channel -r $j.Rid `
        --packTitle 'Oroma Studio' --packAuthors 'Oroma Studio' --mainExe $mainExe --icon $icon --delta None @platformArgs @signArgs
    if ($LASTEXITCODE -ne 0) { throw "[vpk-pack:$($j.Rid)] failed: vpk exited $LASTEXITCODE" }

    # GitHub first (the archive), R2 last (the live feed), so a failed run never points users at missing assets.
    $githubArgs = @('upload', 'github', '--repoUrl', $repoUrl, '--token', $env:GITHUB_TOKEN, '-o', $j.ReleasesDir, '-c', $j.Channel, '--merge', '--publish', '--releaseName', "Oroma $version", '--tag', $Tag)
    if ($pre) { $githubArgs += '--pre' }
    & dotnet vpk @githubArgs
    if ($LASTEXITCODE -ne 0) { throw "[vpk-upload-github:$($j.Channel)] failed: vpk exited $LASTEXITCODE" }

    & dotnet vpk upload s3 --endpoint $env:R2_ENDPOINT --bucket $env:R2_BUCKET --keyId $env:R2_ACCESS_KEY_ID --secret $env:R2_SECRET_ACCESS_KEY --region auto -o $j.ReleasesDir -c $j.Channel --keepMaxReleases 1
    if ($LASTEXITCODE -ne 0) { throw "[vpk-upload-r2:$($j.Channel)] failed: vpk exited $LASTEXITCODE" }

    Write-Host "Released channel '$($j.Channel)' version '$version' to GitHub and Cloudflare R2 (R2 keeps only this latest release)."
}
exit 0
