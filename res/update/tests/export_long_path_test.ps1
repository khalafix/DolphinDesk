$ErrorActionPreference = 'Stop'
$repo = [IO.Path]::GetFullPath((Join-Path $PSScriptRoot '../../..'))
$originalPath = $env:Path
$originalPreinitPath = $env:__VSCMD_PREINIT_PATH
try {
    $paddingIndex = 0
    while ($env:Path.Length -lt 7000) {
        $env:Path += ";C:\DolphinDeskLongPathTest\$paddingIndex\" + ('x' * 65)
        $paddingIndex++
    }
    $env:__VSCMD_PREINIT_PATH = $env:Path
    $bat = Join-Path $repo 'exports/full/export-full.bat'
    & "$env:SystemRoot\System32\cmd.exe" /d /c "call `"$bat`" <nul"
    if ($LASTEXITCODE -ne 0) { throw "Full export failed with a long inherited PATH: $LASTEXITCODE" }
    Write-Host 'PASS: Full BAT completes successfully with a long inherited PATH.'
} finally {
    $env:Path = $originalPath
    $env:__VSCMD_PREINIT_PATH = $originalPreinitPath
}
