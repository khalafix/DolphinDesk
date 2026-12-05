[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)]
    [ValidateSet('lite', 'full')]
    [string]$Edition,
    [Parameter(Mandatory = $true)]
    [string]$OutputDirectory
)

$ErrorActionPreference = 'Stop'
$repo = [IO.Path]::GetFullPath((Join-Path $PSScriptRoot '../..'))
$devtools = Join-Path (Split-Path $repo -Parent) '_devtools'
$vsRoot = 'C:\Program Files\Microsoft Visual Studio\2022\Enterprise'
$python = Join-Path $env:LOCALAPPDATA 'Programs\Python\Python314\python.exe'
$output = [IO.Path]::GetFullPath($OutputDirectory)
$buildLock = $null
$transcribing = $false

function Invoke-CheckedCommand {
    param([string]$Command, [string[]]$Arguments)
    & $Command @Arguments | Out-Host
    if ($LASTEXITCODE -ne 0) {
        throw "Command failed (exit $LASTEXITCODE): $Command $($Arguments -join ' ')"
    }
}

try {
    New-Item -ItemType Directory -Path (Join-Path $repo 'build') -Force | Out-Null
    try {
        $buildLock = [IO.File]::Open((Join-Path $repo 'build/dolphindesk-export.lock'),
            [IO.FileMode]::OpenOrCreate, [IO.FileAccess]::ReadWrite, [IO.FileShare]::None)
    } catch {
        throw 'Another export is running. Wait for it to finish before starting Lite or Full.'
    }
    New-Item -ItemType Directory -Path $output -Force | Out-Null
    Start-Transcript -Path (Join-Path $output 'build.log') -Force | Out-Null
    $transcribing = $true
    Push-Location $repo
    try {
        Write-Host "[1/8] Preparing Windows x64 tools for $Edition"
        $devcmd = Join-Path $vsRoot 'Common7/Tools/VsDevCmd.bat'
        foreach ($required in @($devcmd, $python, (Join-Path $devtools 'flutter/bin/flutter.bat'),
                (Join-Path $devtools 'cargo/bin/cargo.exe'))) {
            if (-not (Test-Path -LiteralPath $required -PathType Leaf)) {
                throw "Missing build tool: $required. Check the tool paths at the top of $PSCommandPath."
            }
        }
        $gitDirectory = Split-Path (Get-Command git.exe -CommandType Application -ErrorAction Stop).Source -Parent
        # VsDevCmd expands inherited paths inside CMD's 8191-character limit.
        $env:Path = @(
            "$env:SystemRoot\System32",
            $env:SystemRoot,
            "$env:SystemRoot\System32\Wbem",
            "$env:SystemRoot\System32\WindowsPowerShell\v1.0",
            $gitDirectory,
            (Split-Path $python -Parent),
            'C:\Program Files (x86)\Microsoft Visual Studio\Installer'
        ) -join ';'
        foreach ($variable in @('INCLUDE', 'LIB', 'LIBPATH', 'EXTERNAL_INCLUDE',
                '__VSCMD_PREINIT_PATH', '__VSCMD_PREINIT_INCLUDE', '__VSCMD_PREINIT_LIB',
                '__VSCMD_PREINIT_LIBPATH', '__VSCMD_PREINIT_EXTERNAL_INCLUDE')) {
            [Environment]::SetEnvironmentVariable($variable, $null, 'Process')
        }
        $vcEnvironment = & cmd.exe /d /s /c "`"$devcmd`" -arch=amd64 -host_arch=amd64 >nul && set"
        if ($LASTEXITCODE -ne 0) { throw 'Visual Studio environment setup failed' }
        foreach ($line in $vcEnvironment) {
            if ($line -match '^([^=]+)=(.*)$') {
                [Environment]::SetEnvironmentVariable($matches[1], $matches[2], 'Process')
            }
        }
        if (-not $env:INCLUDE -or -not $env:LIB) { throw 'MSVC INCLUDE/LIB are missing' }
        $env:CARGO_HOME = Join-Path $devtools 'cargo'
        $env:RUSTUP_HOME = Join-Path $devtools 'rustup'
        $env:LIBCLANG_PATH = Join-Path $devtools 'llvm/bin'
        $env:VCPKG_ROOT = Join-Path $devtools 'vcpkg'
        $env:PUB_CACHE = Join-Path $devtools 'pub-cache'
        $env:NUGET_PACKAGES = Join-Path $devtools 'nuget-cache'
        $env:Path = "$devtools\cargo\bin;$devtools\flutter\bin;$devtools\llvm\bin;$devtools\cmake\bin;$env:Path"
        $projectTarget = Join-Path $repo 'target'
        if (-not (Test-Path -LiteralPath $projectTarget)) {
            $cacheTarget = Join-Path $devtools 'cargo-target'
            New-Item -ItemType Directory -Path $cacheTarget -Force | Out-Null
            New-Item -ItemType Junction -Path $projectTarget -Target $cacheTarget | Out-Null
        }
        $targetItem = Get-Item -LiteralPath $projectTarget -Force
        $env:CARGO_TARGET_DIR = if ($targetItem.LinkType -eq 'Junction') {
            $targetItem.Target[0]
        } else { $projectTarget }
        $env:DOLPHINDESK_UPDATE_URL = if ($Edition -eq 'lite') {
            'https://dolphindesk.ir/lite-version'
        } else { 'https://dolphindesk.ir/full-version' }
        Invoke-CheckedCommand $python @('-c', "import brotli; print('Brotli ready')")
        Invoke-CheckedCommand 'cargo' @('--version')
        Invoke-CheckedCommand 'flutter' @('--version')

        Write-Host '[2/8] Checking versions and existing bridge files'
        $rustVersion = [regex]::Match([IO.File]::ReadAllText((Join-Path $repo 'Cargo.toml')),
            '(?m)^version = "(\d+\.\d+\.\d+)"\r?$').Groups[1].Value
        $packerVersion = [regex]::Match([IO.File]::ReadAllText((Join-Path $repo 'libs/portable/Cargo.toml')),
            '(?m)^version = "(\d+\.\d+\.\d+)"\r?$').Groups[1].Value
        $flutterVersion = [regex]::Match([IO.File]::ReadAllText((Join-Path $repo 'flutter/pubspec.yaml')),
            '(?m)^version:\s*(\d+\.\d+\.\d+)(?:\+\d+)?\s*$').Groups[1].Value
        if (-not $rustVersion -or $rustVersion -ne $packerVersion -or $rustVersion -ne $flutterVersion) {
            throw 'Versions must match in Cargo.toml, libs/portable/Cargo.toml and flutter/pubspec.yaml.'
        }
        foreach ($bridge in @('src/bridge_generated.rs', 'src/bridge_generated.io.rs',
                'flutter/lib/generated_bridge.dart', 'flutter/lib/generated_bridge.freezed.dart')) {
            if (-not (Test-Path -LiteralPath (Join-Path $repo $bridge) -PathType Leaf)) {
                throw "Missing $bridge. Restore compatible generated files from the existing build environment or CI; do not run codegen."
            }
        }
        Invoke-CheckedCommand 'cargo' @('update', '--workspace', '--offline')

        Write-Host '[3/8] Restoring Flutter dependencies and running export checks'
        Push-Location (Join-Path $repo 'flutter')
        try {
            Invoke-CheckedCommand 'flutter' @('pub', 'get', '--offline')
            Invoke-CheckedCommand 'flutter' @('test', '--no-pub', 'test/lite_news_test.dart',
                'test/full_news_pane_test.dart', 'test/dolphindesk_update_test.dart')
        } finally { Pop-Location }

        Write-Host '[4/8] Building the virtual display DLL'
        Invoke-CheckedCommand 'cargo' @('build', '--locked', '--release', '-p', 'dylib_virtual_display')
        Write-Host "[5/8] Building the Rust engine with $env:DOLPHINDESK_UPDATE_URL"
        Invoke-CheckedCommand 'cargo' @('build', '--locked', '--features', 'flutter', '--lib', '--release')

        Write-Host "[6/8] Building the Flutter $Edition interface"
        $lite = if ($Edition -eq 'lite') { 'true' } else { 'false' }
        Push-Location (Join-Path $repo 'flutter')
        try {
            Invoke-CheckedCommand 'flutter' @('build', 'windows', '--release', '--no-pub',
                "--dart-define=DOLPHINDESK_LITE=$lite",
                '--dart-define=DOLPHINDESK_NEWS_URL=https://dolphindesk.ir/news/app')
        } finally { Pop-Location }
        $releaseDir = Join-Path $repo 'flutter/build/windows/x64/runner/Release'
        foreach ($dll in @('librustdesk.dll', 'dylib_virtual_display.dll')) {
            Copy-Item -LiteralPath (Join-Path $env:CARGO_TARGET_DIR "release/$dll") -Destination (Join-Path $releaseDir $dll) -Force
        }

        Write-Host '[7/8] Packaging the single-file executable'
        $stamp = Get-Date -Format 'yyyyMMdd-HHmmss-fff'
        $staging = "build/exports/$stamp/$Edition"
        & (Join-Path $PSScriptRoot 'package_dolphindesk.ps1') -Python $python `
            -OutputDirectory $staging -DownloadBaseUrl "https://dolphindesk.ir/downloads/windows/$Edition" | Out-Host

        Write-Host '[8/8] Verifying and copying the final files beside the BAT'
        $metadataPath = Join-Path $repo "$staging/latest.json"
        $metadata = Get-Content -LiteralPath $metadataPath -Raw -Encoding UTF8 | ConvertFrom-Json
        $exePath = Join-Path $repo "$staging/$rustVersion/dolphindesk.exe"
        $exe = Get-Item -LiteralPath $exePath
        $actualHash = (Get-FileHash -LiteralPath $exePath -Algorithm SHA256).Hash
        if ($metadata.version -ne $rustVersion -or $exe.Length -ne $metadata.size -or $actualHash -ne $metadata.sha256) {
            throw 'The packaged EXE and latest.json do not match.'
        }
        Copy-Item -LiteralPath $exePath -Destination (Join-Path $output 'dolphindesk.exe') -Force
        Copy-Item -LiteralPath $metadataPath -Destination (Join-Path $output 'latest.json') -Force
        Write-Host "SUCCESS: $(Join-Path $output 'dolphindesk.exe')" -ForegroundColor Green
        Write-Host "Update metadata: $(Join-Path $output 'latest.json')"
        Write-Host "Serve latest.json at $env:DOLPHINDESK_UPDATE_URL"
        Write-Host "Archived build: $(Join-Path $repo $staging)"
    } finally { Pop-Location }
} catch {
    Write-Host "EXPORT FAILED: $($_.Exception.Message)" -ForegroundColor Red
    exit 1
} finally {
    if ($transcribing) { Stop-Transcript | Out-Null }
    if ($null -ne $buildLock) { $buildLock.Dispose() }
}
