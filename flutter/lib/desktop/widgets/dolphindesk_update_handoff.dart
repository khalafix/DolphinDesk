// Job data is base64 JSON in the environment, never interpolated into PowerShell.
const dolphinUpdateHandoff = r'''
$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'
$ready = $false
$guard = $null
try {
    $job = [Text.Encoding]::UTF8.GetString([Convert]::FromBase64String($env:DOLPHINDESK_UPDATE_JOB)) | ConvertFrom-Json
    $guard = [IO.File]::Open($job.file, [IO.FileMode]::Open, [IO.FileAccess]::Read, [IO.FileShare]::Read)
    if ($guard.Length -ne $job.size) { throw 'Update size mismatch' }
    $hash = (Get-FileHash -LiteralPath $job.file -Algorithm SHA256).Hash
    if ($hash -ne $job.sha256) { throw 'Update SHA-256 mismatch' }
    $signature = Get-AuthenticodeSignature -LiteralPath $job.file
    if ($job.certificate) {
        if ($signature.Status -ne 'Valid') { throw 'Update publisher signature is not valid' }
        $sha = [Security.Cryptography.SHA256]::Create()
        try {
            $pin = [BitConverter]::ToString($sha.ComputeHash($signature.SignerCertificate.RawData)).Replace('-', '')
        } finally { $sha.Dispose() }
        if ($pin -notin $job.certificate.Split(',')) { throw 'Unexpected update publisher certificate' }
    } elseif ($signature.Status -notin @('Valid', 'NotSigned')) {
        throw 'Update has an invalid digital signature'
    }
    if (-not $job.installed) {
        # Stage beside the original wrapper so replacement stays on one volume.
        $candidate = Join-Path ([IO.Path]::GetDirectoryName($job.target)) ('dolphindesk-' + [Guid]::NewGuid().ToString('N') + '.exe')
        [IO.File]::Copy($job.file, $candidate, $false)
        $candidateGuard = [IO.File]::Open($candidate, 'Open', 'Read', 'Read')
        try {
            if ((Get-FileHash -LiteralPath $candidate -Algorithm SHA256).Hash -ne $job.sha256) { throw 'Staged update SHA-256 mismatch' }
        } catch { $candidateGuard.Dispose(); throw }
    }
    [Console]::Out.WriteLine('ready')
    [Console]::Out.Flush()
    if ([Console]::In.ReadLine() -ne 'apply' -or $job.installed) { return }
    $ready = $true
    $parent = Get-Process -Id $job.pid -ErrorAction SilentlyContinue
    if ($parent -and -not $parent.WaitForExit(120000)) { throw 'Application did not exit; update was not applied' }
    $candidateGuard.Dispose()
    [IO.File]::Replace($candidate, $job.target, [System.Management.Automation.Language.NullString]::Value)
    Start-Process -FilePath $job.target -ErrorAction Stop | Out-Null
} catch {
    if ($ready) {
        Add-Type -AssemblyName System.Windows.Forms
        [Windows.Forms.MessageBox]::Show(('DolphinDesk update could not be started. Open dolphindesk.exe again. ' + $_.Exception.Message), 'DolphinDesk') | Out-Null
    } else {
        [Console]::Out.WriteLine('error:' + $_.Exception.Message)
        [Console]::Out.Flush()
    }
} finally {
    if ($guard) { $guard.Dispose() }
    if ($candidateGuard) { $candidateGuard.Dispose() }
    if ($candidate -and [IO.File]::Exists($candidate)) { [IO.File]::Delete($candidate) }
}
''';
