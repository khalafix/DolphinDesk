[CmdletBinding()]
param(
    [string]$SourceDirectory = 'flutter/build/windows/x64/runner/Release',
    [string]$OutputDirectory = 'build/dolphindesk-release',
    [string]$DownloadBaseUrl = 'https://dolphindesk.ir/downloads/windows',
    [string]$CertificateThumbprint,
    [string]$SignTool = 'signtool.exe',
    [string]$TimestampUrl = 'http://timestamp.digicert.com',
    [string]$Python = 'python'
)
$ErrorActionPreference = 'Stop'
$repo = [IO.Path]::GetFullPath((Join-Path $PSScriptRoot '../..'))
$source = [IO.Path]::GetFullPath((Join-Path $repo $SourceDirectory))
$output = [IO.Path]::GetFullPath((Join-Path $repo $OutputDirectory))
$downloadBase = [Uri]$DownloadBaseUrl
if ($downloadBase.Scheme -ne 'https' -or $downloadBase.UserInfo -or $downloadBase.Query -or $downloadBase.Fragment) {
    throw 'DownloadBaseUrl must be an HTTPS directory without credentials, query or fragment'
}
$app = Join-Path $source 'dolphindesk.exe'
if (-not (Test-Path -LiteralPath $app -PathType Leaf)) { throw "Build the Flutter application first: $app" }
$version = (Get-Item -LiteralPath $app).VersionInfo.ProductVersion.Split('+')[0]
if ($version -notmatch '^\d+\.\d+\.\d+$') { throw "Invalid application version: $version" }
$packerVersion = (Select-String -LiteralPath (Join-Path $repo 'libs/portable/Cargo.toml') -Pattern '^version = "([^"]+)"').Matches[0].Groups[1].Value
if ($version -ne $packerVersion) { throw 'Flutter and portable packer versions must match' }
$reader = [IO.BinaryReader]::new([IO.File]::OpenRead($app))
try {
    $reader.BaseStream.Position = 0x3c
    $peOffset = $reader.ReadInt32()
    $reader.BaseStream.Position = $peOffset + 4
    if ($reader.ReadUInt16() -ne 0x8664) { throw 'This packaging script requires a Windows x64 build' }
} finally { $reader.Dispose() }
$certificatePin = ''
function Sign-ReleaseFile([string]$file) {
    & $SignTool sign /sha1 $CertificateThumbprint /s My /fd SHA256 /tr $TimestampUrl /td SHA256 $file
    if ($LASTEXITCODE -ne 0) { throw "Signing failed: $file" }
    & $SignTool verify /pa $file
    if ($LASTEXITCODE -ne 0) { throw "Signature verification failed: $file" }
}
if ($CertificateThumbprint) {
    $cert = Get-Item -LiteralPath "Cert:\CurrentUser\My\$CertificateThumbprint"
    if (-not $cert.HasPrivateKey) { throw 'The code signing certificate has no accessible private key' }
    $sha = [Security.Cryptography.SHA256]::Create()
    try { $certificatePin = [BitConverter]::ToString($sha.ComputeHash($cert.RawData)).Replace('-', '') }
    finally { $sha.Dispose() }
    Get-ChildItem -LiteralPath $source -Recurse -File |
        Where-Object { $_.Extension -in @('.exe', '.dll') } |
        ForEach-Object { Sign-ReleaseFile $_.FullName }
} else {
    Write-Warning 'No signing certificate supplied. This build is unsigned and can trigger browser/Windows warnings.'
}
$versionDir = Join-Path $output $version
New-Item -ItemType Directory -Path $versionDir -Force | Out-Null
$destination = Join-Path $versionDir 'dolphindesk.exe'
if (Test-Path -LiteralPath $destination) { throw "Release already exists: $destination. Increase the version for a new release." }
$metadataPath = Join-Path $repo 'libs/portable/app_metadata.toml'
$metadata = [IO.File]::ReadAllBytes($metadataPath)
Push-Location $repo
try {
    & $Python libs/portable/generate.py -f $source -o libs/portable -e $app -l 6
    if ($LASTEXITCODE -ne 0) { throw 'Portable packaging failed' }
    $cargoTarget = if ($env:CARGO_TARGET_DIR) { $env:CARGO_TARGET_DIR } else { Join-Path $repo 'target' }
    $packed = Join-Path $cargoTarget 'release/rustdesk-portable-packer.exe'
    Copy-Item -LiteralPath $packed -Destination $destination
    if ($CertificateThumbprint) { Sign-ReleaseFile $destination }
    $release = [ordered]@{
        schema_version = 1
        app = 'dolphindesk'
        version = $version
        platform = 'windows'
        arch = 'x86_64'
        url = "$($DownloadBaseUrl.TrimEnd('/'))/$version/dolphindesk.exe"
        size = (Get-Item -LiteralPath $destination).Length
        sha256 = (Get-FileHash -LiteralPath $destination -Algorithm SHA256).Hash.ToLowerInvariant()
    }
    $json = $release | ConvertTo-Json
    [IO.File]::WriteAllText((Join-Path $output 'latest.json'), $json, [Text.UTF8Encoding]::new($false))
    Write-Host "Executable: $destination"
    Write-Host "Serve latest.json as JSON at https://dolphindesk.ir/last-version (no redirect)."
    if ($certificatePin) { Write-Host "DOLPHINDESK_UPDATE_CERT_SHA256=$certificatePin" }
} finally {
    [IO.File]::WriteAllBytes($metadataPath, $metadata)
    Pop-Location
}
