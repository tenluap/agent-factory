# Pure decision logic for the release-hardening pipeline (scripts/release/release-package.ps1).
# No external process calls here: every function takes its inputs as parameters so it stays
# unit-testable without dotnet, bla-agents, parcel, gpg, or keytool installed.

function Get-RidForPlatform {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)][string]$Platform,
        [string]$Arch = 'x64'
    )
    switch ($Platform) {
        'mac' { if ($Arch -eq 'arm64') { 'osx-arm64' } else { 'osx-x64' } }
        'win' { 'win-x64' }
        'linux' { 'linux-x64' }
        'android' { 'net10.0-android' }
        default { throw [System.ArgumentException]::new("Unknown platform: $Platform") }
    }
}

function Get-PackageFormatsForPlatform {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)][string]$Platform
    )
    switch ($Platform) {
        'mac' { @('dmg', 'pkg', 'zip') }
        'win' { @('nsis', 'msix', 'zip') }
        'linux' { @('deb', 'rpm', 'zip') }
        'android' { @('aab') }
        default { throw [System.ArgumentException]::new("Unknown platform: $Platform") }
    }
}

function Resolve-WindowsSigningMethod {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)][hashtable]$Env
    )
    $required = @('AZURE_TENANT_ID', 'AZURE_CLIENT_ID', 'AZURE_CLIENT_SECRET', 'AZURE_SIGNING_PROFILE')
    $hasAll = $true
    foreach ($key in $required) {
        if (-not $Env.ContainsKey($key) -or [string]::IsNullOrEmpty($Env[$key])) {
            $hasAll = $false
            break
        }
    }
    if ($hasAll) {
        [pscustomobject]@{ Method = 'AzureArtifactSigning'; Warning = $null }
    } else {
        [pscustomobject]@{
            Method  = 'LocalPfx'
            Warning = 'Windows build is signed with a local, untrusted certificate. SmartScreen will warn users until Azure Artifact Signing is configured.'
        }
    }
}

function Resolve-LinuxGpgKey {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)][AllowEmptyString()][string]$GpgListSecretKeysOutput
    )
    $secLine = ($GpgListSecretKeysOutput -split "`n") | Where-Object { $_ -like 'sec:*' } | Select-Object -First 1
    if (-not $secLine) {
        return [pscustomobject]@{ Exists = $false; KeyId = $null }
    }
    $fields = $secLine -split ':'
    [pscustomobject]@{ Exists = $true; KeyId = $fields[4] }
}

function Resolve-AndroidSigningMethod {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)][hashtable]$Env
    )
    $required = @('ANDROID_KEYSTORE_PATH', 'ANDROID_KEYSTORE_PASSWORD', 'ANDROID_KEY_ALIAS', 'ANDROID_KEY_PASSWORD')
    $hasAll = $true
    foreach ($key in $required) {
        if (-not $Env.ContainsKey($key) -or [string]::IsNullOrEmpty($Env[$key])) {
            $hasAll = $false
            break
        }
    }
    if ($hasAll) {
        [pscustomobject]@{ Method = 'Keystore'; Warning = $null }
    } else {
        [pscustomobject]@{
            Method  = 'LocalUploadKeystore'
            Warning = 'Android build is signed with a freshly generated upload keystore. Upload its certificate to Play App Signing before this build means anything to Play.'
        }
    }
}

function Get-AndroidAabFileName {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)][string]$ApplicationId
    )
    "$ApplicationId-Signed.aab"
}

function Get-OutputArtifactFiles {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)][string]$OutputDir
    )
    @(Get-ChildItem -Path $OutputDir -File -Recurse)
}

function Get-WindowsPfxPath {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)][hashtable]$Env
    )
    if ($Env.ContainsKey('WINDOWS_PFX_PATH') -and -not [string]::IsNullOrEmpty($Env['WINDOWS_PFX_PATH'])) {
        [pscustomobject]@{ Path = $Env['WINDOWS_PFX_PATH']; Generate = $false }
    } else {
        [pscustomobject]@{ Path = $null; Generate = $true }
    }
}

function Get-OsShortName {
    # Velopack's channel uses the OS short name, not the platform word: 'win', 'osx' or 'linux'.
    [CmdletBinding()]
    param([Parameter(Mandatory)][string]$Platform)
    switch ($Platform) {
        'win' { 'win' }
        'mac' { 'osx' }
        'linux' { 'linux' }
        default { throw [System.ArgumentException]::new("Unknown platform: $Platform") }
    }
}

function Resolve-TrackFromTag {
    # A release tag names its track: vX.Y.Z -> stable, vX.Y.Z-beta[.N] -> beta, vX.Y.Z-alpha[.N] -> alpha.
    [CmdletBinding()]
    param([Parameter(Mandatory)][string]$Tag)
    $v = $Tag.TrimStart('v', 'V')
    if ($v -match '-alpha') { 'alpha' }
    elseif ($v -match '-beta') { 'beta' }
    else { 'stable' }
}

function Get-PackVersionFromTag {
    # The version vpk packs: the tag without a leading 'v'. Keeps any prerelease suffix (semver), so beta/alpha sort correctly.
    [CmdletBinding()]
    param([Parameter(Mandatory)][string]$Tag)
    $Tag.TrimStart('v', 'V')
}

function Get-UpdateChannel {
    # The Velopack channel a build belongs to: '{rid}-{track}', e.g. 'osx-arm64-beta'. Velopack needs one channel per OS
    # and architecture: two arches in one channel overwrite each other's package and releases.{channel}.json.
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)][string]$Rid,
        [Parameter(Mandatory)][string]$Track
    )
    if ($Rid -notmatch '^(win|osx|linux)-(x64|arm64)$') { throw [System.ArgumentException]::new("Unknown runtime: $Rid") }
    $track = $Track.Trim().ToLowerInvariant()
    if ($track -notin @('stable', 'beta', 'alpha')) { throw [System.ArgumentException]::new("Unknown track: $Track") }
    "$Rid-$track"
}

function Get-VelopackRidsForPlatform {
    # The RIDs a platform publishes for the self-updating download. Both arches land in the one channel.
    [CmdletBinding()]
    param([Parameter(Mandatory)][string]$Platform)
    switch ($Platform) {
        'win' { @('win-x64', 'win-arm64') }
        'mac' { @('osx-x64', 'osx-arm64') }
        'linux' { @('linux-x64', 'linux-arm64') }
        default { throw [System.ArgumentException]::new("Unknown platform: $Platform") }
    }
}

function Test-CanRunBinaryOnThisHost {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)][string]$Platform,
        [Parameter(Mandatory)][bool]$IsWindowsHost,
        [Parameter(Mandatory)][bool]$IsMacHost,
        [Parameter(Mandatory)][bool]$IsLinuxHost
    )
    switch ($Platform) {
        'win' { $IsWindowsHost }
        'mac' { $IsMacHost }
        'linux' { $IsLinuxHost }
        default { $false }
    }
}

Export-ModuleMember -Function Get-RidForPlatform, Get-PackageFormatsForPlatform, Resolve-WindowsSigningMethod, Resolve-LinuxGpgKey, Resolve-AndroidSigningMethod, Get-AndroidAabFileName, Get-OutputArtifactFiles, Get-WindowsPfxPath, Test-CanRunBinaryOnThisHost, Get-OsShortName, Resolve-TrackFromTag, Get-PackVersionFromTag, Get-UpdateChannel, Get-VelopackRidsForPlatform
