BeforeAll {
    Import-Module (Join-Path $PSScriptRoot 'ReleasePackaging.psm1') -Force
}

Describe 'Get-RidForPlatform' {
    It 'maps mac + arm64 to osx-arm64' {
        Get-RidForPlatform -Platform 'mac' -Arch 'arm64' | Should -Be 'osx-arm64'
    }
    It 'maps win to win-x64' {
        Get-RidForPlatform -Platform 'win' | Should -Be 'win-x64'
    }
    It 'throws on an unknown platform' {
        { Get-RidForPlatform -Platform 'bsd' } | Should -Throw '*Unknown platform: bsd*'
    }
}

Describe 'Get-PackageFormatsForPlatform' {
    It 'returns deb, rpm, zip for linux' {
        Get-PackageFormatsForPlatform -Platform 'linux' | Should -Be @('deb', 'rpm', 'zip')
    }
}

Describe 'Resolve-WindowsSigningMethod' {
    It 'picks Azure Artifact Signing when all four env vars are set' {
        $envVars = @{ AZURE_TENANT_ID = 't'; AZURE_CLIENT_ID = 'c'; AZURE_CLIENT_SECRET = 's'; AZURE_SIGNING_PROFILE = 'p' }
        (Resolve-WindowsSigningMethod -Env $envVars).Method | Should -Be 'AzureArtifactSigning'
    }
    It 'falls back to LocalPfx with a warning when env vars are missing' {
        $result = Resolve-WindowsSigningMethod -Env @{}
        $result.Method | Should -Be 'LocalPfx'
        $result.Warning | Should -Match 'SmartScreen'
    }
}

Describe 'Get-RidForPlatform (android)' {
    It 'maps android to the net10.0-android TFM' {
        Get-RidForPlatform -Platform 'android' | Should -Be 'net10.0-android'
    }
}

Describe 'Get-PackageFormatsForPlatform (android)' {
    It 'returns only aab for android' {
        Get-PackageFormatsForPlatform -Platform 'android' | Should -Be @('aab')
    }
}

Describe 'Resolve-AndroidSigningMethod' {
    It 'picks Keystore when all four env vars are set' {
        $envVars = @{ ANDROID_KEYSTORE_PATH = 'k'; ANDROID_KEYSTORE_PASSWORD = 'p'; ANDROID_KEY_ALIAS = 'a'; ANDROID_KEY_PASSWORD = 'kp' }
        (Resolve-AndroidSigningMethod -Env $envVars).Method | Should -Be 'Keystore'
    }
    It 'falls back to LocalUploadKeystore with a warning when env vars are missing' {
        $result = Resolve-AndroidSigningMethod -Env @{}
        $result.Method | Should -Be 'LocalUploadKeystore'
        $result.Warning | Should -Match 'Play App Signing'
    }
}

Describe 'Get-AndroidAabFileName' {
    It 'derives the signed AAB filename from the real ApplicationId' {
        Get-AndroidAabFileName -ApplicationId 'com.oroma.mobile' | Should -Be 'com.oroma.mobile-Signed.aab'
    }
}

Describe 'Get-OutputArtifactFiles' {
    It 'finds files nested in a platform subdirectory (Parcel writes to <output>/macOS/...)' {
        $nested = Join-Path $TestDrive 'macOS'
        New-Item -ItemType Directory -Path $nested -Force | Out-Null
        'x' | Set-Content (Join-Path $nested 'Oroma.zip')
        (Get-OutputArtifactFiles -OutputDir $TestDrive).Count | Should -Be 1
    }
}

Describe 'Get-WindowsPfxPath' {
    It 'reports no generation needed when WINDOWS_PFX_PATH is already set' {
        $result = Get-WindowsPfxPath -Env @{ WINDOWS_PFX_PATH = '/some/cert.pfx' }
        $result.Generate | Should -Be $false
        $result.Path | Should -Be '/some/cert.pfx'
    }
    It 'reports generation needed when WINDOWS_PFX_PATH is unset' {
        (Get-WindowsPfxPath -Env @{}).Generate | Should -Be $true
    }
}

Describe 'Test-CanRunBinaryOnThisHost' {
    It 'can run a mac binary on a mac host' {
        Test-CanRunBinaryOnThisHost -Platform 'mac' -IsWindowsHost $false -IsMacHost $true -IsLinuxHost $false | Should -Be $true
    }
    It 'cannot run a win binary on a mac host' {
        Test-CanRunBinaryOnThisHost -Platform 'win' -IsWindowsHost $false -IsMacHost $true -IsLinuxHost $false | Should -Be $false
    }
    It 'cannot run a linux binary on a mac host' {
        Test-CanRunBinaryOnThisHost -Platform 'linux' -IsWindowsHost $false -IsMacHost $true -IsLinuxHost $false | Should -Be $false
    }
    It 'can run a win binary on a win host' {
        Test-CanRunBinaryOnThisHost -Platform 'win' -IsWindowsHost $true -IsMacHost $false -IsLinuxHost $false | Should -Be $true
    }
}

Describe 'Resolve-LinuxGpgKey' {
    It 'reports no key for empty gpg output' {
        (Resolve-LinuxGpgKey -GpgListSecretKeysOutput '').Exists | Should -Be $false
    }
    It 'parses the key id from a sec: line' {
        $out = "sec:u:4096:1:AABBCCDDEEFF0011:...`nfpr:::::::::AABBCCDDEEFF0011..."
        $result = Resolve-LinuxGpgKey -GpgListSecretKeysOutput $out
        $result.Exists | Should -Be $true
        $result.KeyId | Should -Be 'AABBCCDDEEFF0011'
    }
}

Describe 'Get-OsShortName' {
    It 'maps mac to osx' { Get-OsShortName -Platform 'mac' | Should -Be 'osx' }
    It 'maps win to win' { Get-OsShortName -Platform 'win' | Should -Be 'win' }
    It 'maps linux to linux' { Get-OsShortName -Platform 'linux' | Should -Be 'linux' }
    It 'throws on an unknown platform' { { Get-OsShortName -Platform 'bsd' } | Should -Throw '*Unknown platform: bsd*' }
}

Describe 'Resolve-TrackFromTag' {
    It 'reads stable from a plain version tag' { Resolve-TrackFromTag -Tag 'v1.2.3' | Should -Be 'stable' }
    It 'reads beta from a -beta tag' { Resolve-TrackFromTag -Tag 'v1.2.3-beta.4' | Should -Be 'beta' }
    It 'reads alpha from an -alpha tag' { Resolve-TrackFromTag -Tag '2.0.0-alpha' | Should -Be 'alpha' }
}

Describe 'Get-PackVersionFromTag' {
    It 'strips a leading v' { Get-PackVersionFromTag -Tag 'v1.2.3' | Should -Be '1.2.3' }
    It 'keeps the prerelease suffix' { Get-PackVersionFromTag -Tag 'v1.2.3-beta.4' | Should -Be '1.2.3-beta.4' }
}

Describe 'Get-UpdateChannel' {
    It 'joins the rid and the track' { Get-UpdateChannel -Rid 'osx-arm64' -Track 'beta' | Should -Be 'osx-arm64-beta' }
    It 'keeps the two arches of one OS apart' { Get-UpdateChannel -Rid 'win-x64' -Track 'stable' | Should -Not -Be (Get-UpdateChannel -Rid 'win-arm64' -Track 'stable') }
    It 'lowercases and trims the track' { Get-UpdateChannel -Rid 'win-x64' -Track ' STABLE ' | Should -Be 'win-x64-stable' }
    It 'throws on an unknown track' { { Get-UpdateChannel -Rid 'linux-x64' -Track 'nightly' } | Should -Throw '*Unknown track: nightly*' }
    It 'throws on an unknown runtime' { { Get-UpdateChannel -Rid 'osx' -Track 'stable' } | Should -Throw '*Unknown runtime: osx*' }
}

Describe 'Get-VelopackRidsForPlatform' {
    It 'returns both windows arches' { Get-VelopackRidsForPlatform -Platform 'win' | Should -Be @('win-x64', 'win-arm64') }
    It 'returns both mac arches' { Get-VelopackRidsForPlatform -Platform 'mac' | Should -Be @('osx-x64', 'osx-arm64') }
    It 'returns both linux arches' { Get-VelopackRidsForPlatform -Platform 'linux' | Should -Be @('linux-x64', 'linux-arm64') }
}
