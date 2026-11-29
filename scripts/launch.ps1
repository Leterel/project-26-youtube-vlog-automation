param(
    [ValidateSet('VORSCHAU','UPLOAD')]
    [string]$Mode = 'VORSCHAU'
)

$ErrorActionPreference = 'Stop'

$root = Split-Path -Parent $PSScriptRoot
$python = 'C:\Users\User\AppData\Local\Programs\Python\Python312\python.exe'
$pipeline = Join-Path $PSScriptRoot 'pipeline.py'
$monitor = Join-Path $PSScriptRoot 'monitor.ps1'

$env:PYTHONUTF8 = '1'
$env:PYTHONIOENCODING = 'utf-8'

$logDir = Join-Path $root 'logs'
New-Item -ItemType Directory -Path $logDir -Force | Out-Null

$log = Join-Path $logDir (
    $Mode.ToLower() + '_live_' +
    (Get-Date -Format 'yyyyMMdd_HHmmss_fff') + '.log'
)

$stderr = "$log.stderr"
$stdin = "$log.stdin"

$arguments = "-u `"$pipeline`""

if ($Mode -eq 'UPLOAD') {
    Write-Host 'Vorschau, Beschreibungen und Hashtags kontrolliert?'
    Write-Host 'UPLOAD startet echte YouTube-Uploads.' -ForegroundColor Yellow

    if ((Read-Host 'Zur Freigabe UPLOAD eingeben') -cne 'UPLOAD') {
        Write-Host 'Abgebrochen.'
        exit 1
    }

    $arguments += ' --upload'
    Set-Content -LiteralPath $stdin -Value 'UPLOAD' -Encoding ascii
}
else {
    New-Item -ItemType File -Path $stdin -Force | Out-Null
}

$process = Start-Process `
    -FilePath $python `
    -ArgumentList $arguments `
    -WorkingDirectory $root `
    -RedirectStandardOutput $log `
    -RedirectStandardError $stderr `
    -RedirectStandardInput $stdin `
    -NoNewWindow `
    -PassThru

try {
    & $monitor -Log $log -Mode $Mode -Process $process
}
finally {
    if (-not $process.HasExited) {
        Write-Host "Pipeline laeuft weiter. PID: $($process.Id)"
        Write-Host "Log: $log"
    }
}

if (-not $process.HasExited) {
    exit 1
}

$process.WaitForExit()
$exitCode = $process.ExitCode

if ((Test-Path -LiteralPath $stderr) -and
    (Get-Item -LiteralPath $stderr).Length -gt 0) {

    Get-Content -LiteralPath $stderr |
        Add-Content -LiteralPath $log -Encoding utf8
}

Add-Content -LiteralPath $log `
    -Value "PIPELINE EXITCODE: $exitCode" -Encoding utf8

Remove-Item -LiteralPath $stdin, $stderr -ErrorAction SilentlyContinue

Write-Host "Log: $log"
exit $exitCode
