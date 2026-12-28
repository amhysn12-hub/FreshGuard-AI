# Build with the local signing identity. Never copy private keys into the repository.
[CmdletBinding()]
param([string]$Targets = 'android-arm64')
$ErrorActionPreference = 'Stop'
$root = Join-Path $env:LOCALAPPDATA 'FreshGuard'
$key = Join-Path $root 'release11/freshguard-release.p12'
$secret = Join-Path $root 'release11/signing.dpapi'
$ca = Join-Path $root 'lan/discovery/ca.pem'
foreach ($file in $key,$secret,$ca) {
    if (!(Test-Path -LiteralPath $file -PathType Leaf)) { throw "Missing local release input: $file" }
}
$password = ConvertTo-SecureString (Get-Content -LiteralPath $secret -Raw).Trim()
$previousKey = $env:FG_RELEASE_KEY
$previousPassword = $env:FG_SIGNING_PASSWORD
Push-Location $PSScriptRoot
try {
    $env:FG_RELEASE_KEY = $key
    $env:FG_SIGNING_PASSWORD = [System.Net.NetworkCredential]::new('', $password).Password
    $certificate = [Convert]::ToBase64String([IO.File]::ReadAllBytes($ca))
    & flutter build apk --release --target-platform $Targets --dart-define=FRESH_GUARD_API=https://freshguard.local:8443 "--dart-define=FRESH_GUARD_CA=$certificate"
    if ($LASTEXITCODE -ne 0) { throw 'Flutter release build failed.' }
} finally {
    $env:FG_RELEASE_KEY = $previousKey
    $env:FG_SIGNING_PASSWORD = $previousPassword
    $password.Dispose()
    Pop-Location
}
