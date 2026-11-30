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
$autoShutdown = $false

if ($Mode -eq 'UPLOAD') {
    Write-Host 'Vorschau, Beschreibungen und Hashtags kontrolliert?'
    Write-Host 'UPLOAD startet echte YouTube-Uploads.' -ForegroundColor Yellow

    if ((Read-Host 'Zur Freigabe UPLOAD eingeben') -cne 'UPLOAD') {
        Write-Host 'Abgebrochen.'
        exit 1
    }

    Write-Host ''
    Write-Host 'Optional: PC nach erfolgreichem Upload herunterfahren.'
    Write-Host 'ACHTUNG: Offene Programme werden dabei zwangsweise geschlossen.' -ForegroundColor Yellow

    $autoShutdown = (
        (Read-Host 'AUTO-SHUTDOWN aktivieren? [j/N]') -eq 'j'
    )

    if ($autoShutdown) {
        Write-Host 'AUTO-SHUTDOWN AKTIV' -ForegroundColor Cyan
    }
    else {
        Write-Host 'AUTO-SHUTDOWN DEAKTIVIERT'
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
    $null = $process.Handle

    try {
        & $monitor -Log $log -Mode $Mode -Process $process
    }
    catch {
        Write-Warning "TUI-Fehler: $_"
        Write-Host 'Warte auf den unabhaengigen Pipelineabschluss.'
        $process.WaitForExit()
    }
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
if ($Mode -eq 'UPLOAD' -and $autoShutdown) {
    $result = @(Get-Content -LiteralPath $log -Encoding utf8)

    $header = $result |
        Where-Object { $_ -match '^INPUT:\s*\d+\s*MP4' } |
        Select-Object -Last 1

    $expected = 0

    if ($header -match '^INPUT:\s*(\d+)\s*MP4') {
        $expected = [int]$Matches[1]
    }

    $completed = @($result | Where-Object {
        $_ -match '^\s*(OK: https://|Bereits auf YouTube vorhanden:|Laut lokalem Status bereits hochgeladen:|Schon hochgeladen:)'
    }).Count

    $failures = @($result | Where-Object {
        $_ -match '^\s*FEHLER:'
    }).Count

    if (
        $null -ne $exitCode -and
        $exitCode -eq 0 -and
        $expected -gt 0 -and
        $completed -eq $expected -and
        $failures -eq 0 -and
        ($result -match 'Fertig\. Fehler: 0\.')
    ) {
        Write-Host 'UPLOAD ERFOLGREICH.' -ForegroundColor Green
        Write-Host 'Shutdown in 60 Sekunden.'
        Write-Host 'Abbrechen: shutdown.exe /a'

        shutdown.exe /s /f /t 60

        if ($LASTEXITCODE -ne 0) {
            Write-Warning 'Windows-Shutdown fehlgeschlagen.'
        }
    }
    else {
        Write-Warning 'Uploadabschluss nicht bestaetigt. Kein Shutdown.'
    }
}

exit $exitCode
