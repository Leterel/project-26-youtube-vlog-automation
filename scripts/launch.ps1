param(
    [ValidateSet('VORSCHAU','UPLOAD')]
    [string]$Mode = 'VORSCHAU'
)

$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$python = 'C:\Users\User\AppData\Local\Programs\Python\Python312\python.exe'
$pipeline = Join-Path $PSScriptRoot 'pipeline.py'
$monitor = Join-Path $PSScriptRoot 'monitor.ps1'

$logDir = Join-Path $root 'logs'
New-Item -ItemType Directory -Path $logDir -Force | Out-Null

$log = Join-Path $logDir (
    $Mode.ToLower() + '_live_' +
    (Get-Date -Format 'yyyyMMdd_HHmmss_fff') + '.log'
)

New-Item -ItemType File -Path $log | Out-Null

$arguments = "-NoExit -NoProfile -File `"$monitor`" -Log `"$log`" -Mode $Mode"

Start-Process -FilePath (Get-Command pwsh).Source `
    -ArgumentList $arguments

$pipelineArgs = @('-u', $pipeline)

if ($Mode -eq 'UPLOAD') {
    $pipelineArgs += '--upload'
}

$exitCode = 1

Push-Location -LiteralPath $root

try {
    & $python @pipelineArgs 2>&1 |
        ForEach-Object {
            $line = "$_"
            Write-Host $line
            Add-Content -LiteralPath $log -Value $line -Encoding utf8
        }

    $exitCode = $LASTEXITCODE
}
finally {
    Add-Content -LiteralPath $log `
        -Value "PIPELINE EXITCODE: $exitCode" `
        -Encoding utf8

    Pop-Location
}

Write-Host "Log: $log"
exit $exitCode
